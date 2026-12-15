import Foundation
import Network

/// Tiny LAN remote for presentations: serves a phone-friendly control page and
/// JSON state on a local TCP port. Intended for trusted local networks only.
final class RemoteControlServer: @unchecked Sendable {
    private let queue = DispatchQueue(label: "dev.muyan.remote")
    private var listener: NWListener?
    private let port: UInt16

    /// Returns current presentation state JSON (called from the server queue).
    var stateProvider: (() -> String)?
    /// Handles "/api/<action>" paths (next/prev/back/black/white/start/end/whitecanvas).
    var actionHandler: ((String) -> Void)?
    /// Optional 4-digit access code required as ?k= on every request.
    var accessCode: String = ""

    init(port: UInt16 = 8765) {
        self.port = port
    }

    func start() throws {
        stop()
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        let listener = try NWListener(using: params, on: NWEndpoint.Port(rawValue: port)!)
        listener.newConnectionHandler = { [weak self] conn in
            self?.handle(conn)
        }
        listener.stateUpdateHandler = { state in
            if case .failed = state { NSLog("Muyan remote listener failed: \(state)") }
        }
        listener.start(queue: queue)
        self.listener = listener
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    private func handle(_ conn: NWConnection) {
        conn.start(queue: queue)
        receive(on: conn, buffer: Data())
    }

    private func receive(on conn: NWConnection, buffer: Data) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            guard let self else { conn.cancel(); return }
            var buf = buffer
            if let data { buf.append(data) }
            if buf.count < 16384, !buf.contains(Data("\r\n\r\n".utf8)), data != nil {
                self.receive(on: conn, buffer: buf)
                return
            }
            let text = String(decoding: buf, as: UTF8.self)
            let first = text.split(separator: "\r\n", maxSplits: 1).first.map(String.init) ?? ""
            let parts = first.split(separator: " ")
            let path = parts.count > 1 ? String(parts[1]) : "/"
            self.respond(path: path, conn: conn)
        }
    }

    private func respond(path: String, conn: NWConnection) {
        let pieces = path.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        let pathOnly = String(pieces.first ?? "/")
        let query = pieces.count > 1 ? String(pieces[1]) : ""
        let token = query.split(separator: "&").map { String($0) }
            .first(where: { $0.hasPrefix("k=") })?.dropFirst(2) ?? ""
        if !accessCode.isEmpty && String(token) != accessCode {
            if pathOnly.hasPrefix("/api/") {
                send(status: "403 Forbidden", body: "{\"error\":\"forbidden\"}", contentType: "application/json", conn: conn)
            } else {
                send(status: "403 Forbidden", body: "<html><body style='font-family:-apple-system;padding:24px'><h2>遥控口令不正确</h2><p>请使用幕演弹窗里带 ?k= 口令的完整链接。</p></body></html>", contentType: "text/html; charset=utf-8", conn: conn)
            }
            return
        }
        if pathOnly == "/api/events" {
            streamEvents(conn: conn)
            return
        }
        if pathOnly.hasPrefix("/api/") {
            let action = String(pathOnly.dropFirst(5))
            if action != "state" {
                actionHandler?(action)
            }
            // Give main-thread actions a moment to take effect before reading state.
            queue.asyncAfter(deadline: .now() + (action == "state" ? 0 : 0.08)) { [weak self] in
                let json = self?.stateProvider?() ?? "{}"
                self?.send(json: json, conn: conn)
            }
            return
        }
        let html = RemoteControlServer.page.replacingOccurrences(of: "__TOKEN__", with: accessCode)
        send(html: html, conn: conn)
    }

    /// Server-Sent Events stream: pushes state every ~350ms so the phone page
    /// updates without polling.
    private func streamEvents(conn: NWConnection) {
        let header = "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\nCache-Control: no-cache\r\nConnection: keep-alive\r\nAccess-Control-Allow-Origin: *\r\n\r\n"
        conn.send(content: Data(header.utf8), completion: .contentProcessed { [weak self] error in
            if error != nil { conn.cancel(); return }
            self?.pumpEvents(conn: conn)
        })
    }

    private func pumpEvents(conn: NWConnection) {
        let json = stateProvider?() ?? "{}"
        let payload = "data: \(json)\n\n"
        conn.send(content: Data(payload.utf8), completion: .contentProcessed { [weak self] error in
            if error != nil { conn.cancel(); return }
            guard let self else { conn.cancel(); return }
            self.queue.asyncAfter(deadline: .now() + 0.35) {
                self.pumpEvents(conn: conn)
            }
        })
    }

    private func send(status: String, body: String, contentType: String, conn: NWConnection) {
        send(response: "HTTP/1.1 \(status)\r\nContent-Type: \(contentType)\r\nContent-Length: \(Data(body.utf8).count)\r\nConnection: close\r\n\r\n\(body)", conn: conn)
    }

    private func send(json: String, conn: NWConnection) {
        send(response: "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nAccess-Control-Allow-Origin: *\r\nContent-Length: \(Data(json.utf8).count)\r\nConnection: close\r\n\r\n\(json)", conn: conn)
    }

    private func send(html: String, conn: NWConnection) {
        send(response: "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(Data(html.utf8).count)\r\nConnection: close\r\n\r\n\(html)", conn: conn)
    }

    private func send(response: String, conn: NWConnection) {
        conn.send(content: Data(response.utf8), completion: .contentProcessed { _ in conn.cancel() })
    }

    static let page = """
    <!doctype html><html lang="zh"><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width,initial-scale=1,user-scalable=no">
    <title>幕演 · 遥控</title>
    <style>
    body{margin:0;font-family:-apple-system,system-ui,sans-serif;background:#101114;color:#f5f5f7;padding:18px;}
    h1{font-size:19px;margin:0 0 8px;font-weight:600}
    #state{font-size:14px;color:#a1a1aa;margin-bottom:16px;min-height:20px}
    #notes{font-size:15px;line-height:1.45;white-space:pre-wrap;background:#1c1c1e;border-radius:12px;padding:12px;margin-bottom:14px;color:#e5e5ea;min-height:22px}
    #timer{font-variant-numeric:tabular-nums}
    .grid{display:grid;grid-template-columns:1fr 1fr;gap:12px}
    button{appearance:none;border:0;border-radius:14px;background:#2c2c2e;color:#fff;font-size:18px;font-weight:600;padding:20px 10px;min-height:76px;}
    button:active{background:#3a3a3c}
    .primary{background:#0a84ff}.danger{background:#ff453a}.wide{grid-column:1/-1}
    </style></head><body>
    <h1>幕演 · 手机遥控</h1><div id="state">连接中…</div>
    <div id="notes">本页无备注</div>
    <div class="grid">
      <button class="primary" onclick="act('prev')">◀ 上一页</button>
      <button class="primary" onclick="act('next')">下一页 ▶</button>
      <button onclick="act('back')">↩ 返回上页</button>
      <button onclick="act('whitecanvas')">白画布</button>
      <button onclick="act('timer')">⏯ 计时</button>
      <button onclick="act('black')">黑屏 / 恢复</button>
      <button onclick="act('white')">白屏 / 恢复</button>
      <button class="wide danger" onclick="act('end')">结束演讲</button>
    </div>
    <script>
    const K='__TOKEN__';
    function url(a){return '/api/'+a+'?k='+encodeURIComponent(K);}
    function act(a){fetch(url(a)).then(r=>r.json()).then(show).catch(()=>{});}
    function fmt(sec){sec=Math.max(0,sec|0);var m=Math.floor(sec/60);var s=sec%60;return (m<10?'0':'')+m+':'+(s<10?'0':'')+s;}
    function show(s){
      var el=document.getElementById('state');
      var nt=document.getElementById('notes');
      if(!s.presenting){el.textContent='当前未在演讲';nt.textContent='';return;}
      el.innerHTML='第 '+(s.slide||0)+' / '+(s.total||0)+' 页 · <span id="timer">'+(s.timerRunning?'▶ ':'⏸ ')+fmt(s.elapsed||0)+'</span>'+
        (s.black?' · 黑屏':(s.white?' · 白屏':''))+(s.whiteCanvas?' · 白画布':'');
      nt.textContent=(s.notes && s.notes.length)?s.notes:'本页无备注';
    }
    function poll(){fetch(url('state')).then(r=>r.json()).then(show).catch(()=>{});}
    try{
      var es=new EventSource(url('events'));
      es.onmessage=function(ev){try{show(JSON.parse(ev.data));}catch(e){}};
      es.onerror=function(){};
    }catch(e){}
    poll();
    </script></body></html>
    """
}
