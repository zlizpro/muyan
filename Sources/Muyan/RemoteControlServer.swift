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
        if path.hasPrefix("/api/") {
            let action = String(path.dropFirst(5).split(separator: "?").first ?? "")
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
        send(html: RemoteControlServer.page, conn: conn)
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
    .grid{display:grid;grid-template-columns:1fr 1fr;gap:12px}
    button{appearance:none;border:0;border-radius:14px;background:#2c2c2e;color:#fff;font-size:18px;font-weight:600;padding:20px 10px;min-height:76px;}
    button:active{background:#3a3a3c}
    .primary{background:#0a84ff}.danger{background:#ff453a}.wide{grid-column:1/-1}
    </style></head><body>
    <h1>幕演 · 手机遥控</h1><div id="state">连接中…</div>
    <div class="grid">
      <button class="primary" onclick="act('prev')">◀ 上一页</button>
      <button class="primary" onclick="act('next')">下一页 ▶</button>
      <button onclick="act('back')">↩ 返回上页</button>
      <button onclick="act('whitecanvas')">白画布</button>
      <button onclick="act('black')">黑屏 / 恢复</button>
      <button onclick="act('white')">白屏 / 恢复</button>
      <button class="wide danger" onclick="act('end')">结束演讲</button>
    </div>
    <script>
    function act(a){fetch('/api/'+a).then(r=>r.json()).then(show).catch(()=>{});}
    function show(s){
      var el=document.getElementById('state');
      if(!s.presenting){el.textContent='当前未在演讲';return;}
      el.textContent='第 '+(s.slide||0)+' / '+(s.total||0)+' 页'+
        (s.black?' · 黑屏':(s.white?' · 白屏':''))+(s.whiteCanvas?' · 白画布':'');
    }
    function poll(){fetch('/api/state').then(r=>r.json()).then(show).catch(()=>{});}
    setInterval(poll,800);poll();
    </script></body></html>
    """
}
