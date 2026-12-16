import Foundation
import MuyanCore
import Network

/// Tiny LAN remote for presentations: serves a phone-friendly control page,
/// pairing page, JSON state and an SSE state stream on a local TCP port.
/// Phones pair once with a 6-digit code and keep a device token (localStorage).
final class RemoteControlServer: @unchecked Sendable {
    private let queue = DispatchQueue(label: "dev.muyan.remote")
    private let queueKey = DispatchSpecificKey<UInt8>()
    private var listener: NWListener?
    private var activeConnections: [ObjectIdentifier: NWConnection] = [:]
    private let maxConnections = 32
    private let port: UInt16

    /// Current 6-digit pairing code shown on the Mac.
    var pairingCode: String = ""
    /// Pairing code expiry (nil = never expires).
    var pairingCodeExpiresAt: Date?
    private var pairingLimiter = PairingAttemptLimiter()
    /// Tokens of paired phones.
    var trustedTokens: Set<String> = []
    /// Called when pairing adds a token (for Keychain persistence).
    var onTokensChanged: (([String]) -> Void)?

    var stateProvider: (() -> String)?
    var actionHandler: ((String, [String: String]) -> Void)?

    init(port: UInt16 = 8765) {
        self.port = port
        queue.setSpecific(key: queueKey, value: 1)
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
        let work: () -> Void = { [weak self] in
            guard let self else { return }
            self.listener?.cancel()
            self.listener = nil
            for (_, conn) in self.activeConnections { conn.cancel() }
            self.activeConnections.removeAll()
        }
        if DispatchQueue.getSpecific(key: queueKey) != nil {
            work()
        } else {
            queue.sync(execute: work)
        }
    }

    private func handle(_ conn: NWConnection) {
        guard activeConnections.count < maxConnections else {
            conn.cancel()
            return
        }
        let id = ObjectIdentifier(conn)
        activeConnections[id] = conn
        conn.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled:
                self?.activeConnections.removeValue(forKey: id)
            default:
                break
            }
        }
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
            let head = text.components(separatedBy: "\r\n\r\n").first ?? text
            let lines = head.components(separatedBy: "\r\n")
            let first = lines.first ?? ""
            let parts = first.split(separator: " ")
            let target = parts.count > 1 ? String(parts[1]) : "/"
            self.respond(target: target, headerLines: lines, conn: conn)
        }
    }

    private func queryParams(_ query: String) -> [String: String] {
        var out: [String: String] = [:]
        for pair in query.split(separator: "&") {
            let kv = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            let key = String(kv.first ?? "").removingPercentEncoding ?? String(kv.first ?? "")
            let val = kv.count > 1 ? (String(kv[1]).removingPercentEncoding ?? String(kv[1])) : ""
            out[key] = val
        }
        return out
    }

    private func respond(target: String, headerLines: [String], conn: NWConnection) {
        let pieces = target.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        let pathOnly = String(pieces.first ?? "/")
        let query = pieces.count > 1 ? String(pieces[1]) : ""
        let params = queryParams(query)
        var headers: [String: String] = [:]
        for line in headerLines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let name = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[name] = value
        }

        if pathOnly == "/" {
            send(html: RemoteControlServer.page, conn: conn)
            return
        }

        if pathOnly == "/api/pair" {
            let now = Date()
            if pairingLimiter.isLimited(now: now) {
                send(status: "429 Too Many Requests", body: "{\"error\":\"too_many_attempts\"}", contentType: "application/json", conn: conn)
                return
            }
            if RemotePairingPolicy.codeExpired(pairingCodeExpiresAt, now: now) {
                send(status: "403 Forbidden", body: "{\"error\":\"code_expired\"}", contentType: "application/json", conn: conn)
                return
            }
            guard let code = params["code"],
                  RemotePairingPolicy.isValidCode(code, expected: pairingCode, expiresAt: pairingCodeExpiresAt, now: now) else {
                pairingLimiter.recordFailure(now: now)
                send(status: "403 Forbidden", body: "{\"error\":\"invalid_code\"}", contentType: "application/json", conn: conn)
                return
            }
            let token = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
            trustedTokens.insert(token)
            onTokensChanged?(Array(trustedTokens))
            let cookie = "\(RemoteControlServer.cookieName)=\(token); Path=/; HttpOnly; SameSite=Strict"
            send(status: "200 OK", body: "{\"token\":\"\(token)\"}", contentType: "application/json", conn: conn,
                 extraHeaders: ["Set-Cookie": cookie])
            return
        }

        guard pathOnly.hasPrefix("/api/") else {
            send(status: "404 Not Found", body: "{}", contentType: "application/json", conn: conn)
            return
        }

        // Authorization: header or HttpOnly cookie only (never URL query).
        var token: String?
        if let h = headers["x-muyan-token"], !h.isEmpty {
            token = h
        } else if let auth = headers["authorization"], auth.lowercased().hasPrefix("bearer ") {
            token = String(auth.dropFirst(7)).trimmingCharacters(in: .whitespaces)
        } else if let cookie = headers["cookie"] {
            let prefix = RemoteControlServer.cookieName + "="
            if let range = cookie.range(of: prefix) {
                let rest = cookie[range.upperBound...]
                token = String(rest.split(separator: ";").first ?? "").trimmingCharacters(in: .whitespaces)
            }
        }
        let authorized = token.map { trustedTokens.contains($0) } ?? false
        guard authorized else {
            send(status: "401 Unauthorized", body: "{\"error\":\"unauthorized\"}", contentType: "application/json", conn: conn)
            return
        }

        if pathOnly == "/api/events" {
            streamEvents(conn: conn)
            return
        }
        if pathOnly == "/api/rotate", let old = token {
            let newToken = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
            trustedTokens.remove(old)
            trustedTokens.insert(newToken)
            onTokensChanged?(Array(trustedTokens))
            let cookie = "\(RemoteControlServer.cookieName)=\(newToken); Path=/; HttpOnly; SameSite=Strict"
            send(status: "200 OK", body: "{\"token\":\"\(newToken)\"}", contentType: "application/json", conn: conn,
                 extraHeaders: ["Set-Cookie": cookie])
            return
        }
        let action = String(pathOnly.dropFirst(5))
        if action != "state" {
            actionHandler?(action, params)
        }
        queue.asyncAfter(deadline: .now() + (action == "state" ? 0 : 0.08)) { [weak self] in
            let json = self?.stateProvider?() ?? "{}"
            self?.send(status: "200 OK", body: json, contentType: "application/json", conn: conn)
        }
    }

    /// Server-Sent Events stream: pushes state every ~350ms.
    private func streamEvents(conn: NWConnection) {
        let header = "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\nCache-Control: no-cache\r\nX-Content-Type-Options: nosniff\r\nConnection: keep-alive\r\n\r\n"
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

    private func send(status: String, body: String, contentType: String, conn: NWConnection,
                      extraHeaders: [String: String] = [:]) {
        var head = "HTTP/1.1 \(status)\r\nContent-Type: \(contentType)\r\nContent-Length: \(Data(body.utf8).count)\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nConnection: close\r\n"
        for (k, v) in extraHeaders { head += "\(k): \(v)\r\n" }
        send(response: head + "\r\n\(body)", conn: conn)
    }

    private func send(html: String, conn: NWConnection) {
        send(status: "200 OK", body: html, contentType: "text/html; charset=utf-8", conn: conn)
    }

    private func send(response: String, conn: NWConnection) {
        conn.send(content: Data(response.utf8), completion: .contentProcessed { _ in conn.cancel() })
    }

    static let cookieName = "muyan_token"

    static let page = """
    <!doctype html><html lang="zh"><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width,initial-scale=1,user-scalable=no">
    <title>幕演 · 遥控</title>
    <style>
    body{margin:0;font-family:-apple-system,system-ui,sans-serif;background:#101114;color:#f5f5f7;padding:18px;}
    h1{font-size:19px;margin:0 0 8px;font-weight:600}
    #state{font-size:14px;color:#a1a1aa;margin-bottom:16px;min-height:20px}
    #notes{font-size:15px;line-height:1.45;white-space:pre-wrap;background:#1c1c1e;border-radius:12px;padding:12px;margin-bottom:14px;color:#e5e5ea;min-height:22px}
    .grid{display:grid;grid-template-columns:1fr 1fr;gap:12px}
    button{appearance:none;border:0;border-radius:14px;background:#2c2c2e;color:#fff;font-size:18px;font-weight:600;padding:20px 10px;min-height:76px;}
    button:active{background:#3a3a3c}
    .primary{background:#0a84ff}.danger{background:#ff453a}.wide{grid-column:1/-1}
    #pairView{display:none;max-width:360px;margin:40px auto;text-align:center}
    #pairView p{color:#a1a1aa;font-size:14px;line-height:1.5}
    #code{font-size:32px;letter-spacing:8px;text-align:center;width:220px;padding:12px;border-radius:12px;border:1px solid #3a3a3c;background:#1c1c1e;color:#fff;margin:14px 0}
    #pairErr{color:#ff453a;min-height:20px;margin-top:10px;font-size:14px}
    #pad{touch-action:none;height:120px;border-radius:16px;background:#1c1c1e;border:1px solid #3a3a3c;display:flex;align-items:center;justify-content:center;color:#8e8e93;font-size:14px;margin-bottom:14px;user-select:none;-webkit-user-select:none}
    #pad.active{background:#0a84ff33;border-color:#0a84ff;color:#fff}
    .row3{display:grid;grid-template-columns:1fr 1fr 1fr;gap:8px;margin-bottom:12px}
    .row3 button{font-size:14px;min-height:50px;padding:8px 4px}
    body.clicker #pad, body.clicker .row3, body.clicker .grid button:not(.primary), body.clicker .grid button.danger { display:none !important; }
    body.clicker .grid { grid-template-columns:1fr 1fr; gap:16px; margin-top:16px; }
    body.clicker .grid button.primary { font-size:22px; min-height:130px; border-radius:18px; }
    body.clicker #notes { font-size:20px; line-height:1.55; min-height:120px; }
    body.clicker #toggleClicker { position:sticky; top:0; z-index:5; margin-bottom:10px; width:100%; }

    </style></head><body>
    <div id="pairView">
      <h1>配对幕演遥控</h1>
      <p>在 Mac 的「手机遥控」弹窗中查看 6 位配对码并输入：</p>
      <input id="code" inputmode="numeric" maxlength="6" placeholder="000000">
      <button class="primary wide" onclick="pair()">配对并连接</button>
      <div id="pairErr"></div>
    </div>
    <div id="ctrl" style="display:none">
      <h1>幕演 · 手机遥控</h1><button id="toggleClicker" onclick="toggleClicker()">🎛 Clicker 模式</button><div id="state">连接中…</div>
      <div id="notes">本页无备注</div>
      <button id="startTalk" class="primary wide" onclick="act('start')" style="display:none;margin-bottom:12px;min-height:60px;font-size:18px">▶ 开始演讲</button>
      <div id="pad">☝ 按住拖动：远程激光指针</div>
      <div class="row3">
        <button onclick="act('zoomin')">🔍 放大</button>
        <button onclick="act('zoomout')">🔎 缩小</button>
        <button onclick="act('zoomreset')">1:1</button>
      </div>
      <div class="row3" style="grid-template-columns:1fr">
        <button onclick="setTimer()">⏲ 设置倒计时</button>
      </div>
      <div class="grid">
        <button class="primary" onclick="act('prev')">◀ 上一页</button>
        <button class="primary" onclick="act('next')">下一页 ▶</button>
        <button onclick="act('back')">↩ 返回上页</button>
        <button onclick="act('whitecanvas')">白画布</button>
        <button onclick="act('timer')">⏯ 计时</button>
        <button onclick="act('black')">黑屏 / 恢复</button>
        <button onclick="act('white')">白屏 / 恢复</button>
        <button onclick="act('freeze')">❄ 冻结 / 恢复</button>
        <button class="wide danger" onclick="act('end')">结束演讲</button>
      </div>
    </div>
    <script>
    var paired = localStorage.getItem('muyan_paired') === '1';
    var K = new URLSearchParams(location.search).get('k') || '';
    var es = null;
    function apiUrl(a){ return '/api/'+a; }
    function showPair(){ document.getElementById('ctrl').style.display='none'; document.getElementById('pairView').style.display='block'; if(es){es.close(); es=null;} }
    function showControl(){ document.getElementById('pairView').style.display='none'; document.getElementById('ctrl').style.display='block'; connect(); }
    function toggleClicker(){
      var on = document.body.classList.toggle('clicker');
      document.getElementById('toggleClicker').textContent = on ? '↩ 退出 Clicker' : '🎛 Clicker 模式';
    }
    function pairWith(code){
      return fetch('/api/pair?code='+encodeURIComponent(code)).then(function(r){
        if(!r.ok) return r.json().catch(function(){return {};}).then(function(j){ throw new Error(j.error||'bad'); });
        return r.json();
      }).then(function(j){
        localStorage.removeItem('muyan_token');
        localStorage.setItem('muyan_paired','1');
        paired = true; showControl();
      });
    }
    function showPairErr(err){
      var msg=(err&&err.message==='code_expired')?'配对码已过期，请在 Mac 刷新手机遥控配对码':'配对码不正确，请重试';
      if(err&&err.message==='too_many_attempts') msg='尝试次数过多，请 1 分钟后再试';
      document.getElementById('pairErr').textContent=msg;
    }
    function pair(){
      document.getElementById('pairErr').textContent='';
      pairWith(document.getElementById('code').value.trim()).catch(showPairErr);
    }
    function fmt(sec){sec=Math.max(0,sec|0);var m=Math.floor(sec/60);var s=sec%60;return (m<10?'0':'')+m+':'+(s<10?'0':'')+s;}
    function show(s){
      var el=document.getElementById('state'); var nt=document.getElementById('notes');
      var sb=document.getElementById('startTalk');
      if(!s.presenting){
        if(sb){ sb.style.display=(s.hasDocument!==false)?'block':'none'; }
        if(s.hasDocument===false){
          el.textContent='已连接 · 请先在 Mac 打开文档';
          nt.textContent='打开文档后即可开始演讲或用手机遥控。';
        } else {
          el.textContent='已连接 · 等待演讲开始';
          nt.textContent='当前文档：'+(s.docTitle||'未命名')+'\n点击「开始演讲」或 Mac 上的开始演讲后自动进入控制界面。';
        }
        return;
      }
      if(sb){ sb.style.display='none'; }
      var br=(s.breakRemaining>0)?(' · 休息中 '+fmt(s.breakRemaining)):'';
      var zm=(s.zoom&&s.zoom>1)?(' · 缩放 '+Math.round(s.zoom*100)+'%'):'';
      var tm=(s.timerMode==='countdown'&&s.timerTarget>0)?(' · 倒计时 '+fmt(s.timerTarget)):'';
      el.innerHTML='第 '+(s.slide||0)+' / '+(s.total||0)+' 页 · <span>'+(s.timerRunning?'▶ ':'⏸ ')+fmt(s.elapsed||0)+'</span>'+tm+
        (s.black?' · 黑屏':(s.white?' · 白屏':''))+(s.frozen?' · ❄ 冻结':'')+br+zm+(s.whiteCanvas?' · 白画布':'');
      renderNotes(s);
    }
    function renderNotes(s){
      var nt=document.getElementById('notes');
      var raw=(s.notes||'');
      if(!raw){nt.textContent='本页无备注';return;}
      var start=0, cur=0, segs=[], idx;
      while((idx=raw.indexOf('[click',start))>=0){
        var close=raw.indexOf(']',idx); if(close<0) break;
        segs.push({step:cur,text:raw.slice(start,idx)});
        var marker=raw.slice(idx+6,close);
        if(marker.charAt(0)===':') cur=parseInt(marker.slice(1),10)||0; else cur++;
        start=close+1;
      }
      if(start===0){ nt.textContent=raw; return; }
      segs.push({step:cur,text:raw.slice(start)});
      var f=typeof s.fragment==='number'?s.fragment:0; var active=-1;
      for(var i=0;i<segs.length;i++){ if(segs[i].step<=f) active=i; }
      nt.innerHTML='';
      segs.forEach(function(seg,i){ var sp=document.createElement('span'); sp.textContent=seg.text; if(i===active){sp.style.background='rgba(255,214,10,0.28)'; sp.style.borderRadius='4px';} nt.appendChild(sp); });
    }
    function handleAuth(r){
      if(r.status===401){ localStorage.removeItem('muyan_paired'); paired=false; showPair(); return null; }
      return r.ok ? r.json() : null;
    }
    function act(a){ fetch(apiUrl(a)).then(handleAuth).then(function(s){if(s) show(s);}).catch(function(){}); }
    function poll(){ fetch(apiUrl('state')).then(handleAuth).then(function(s){if(s) show(s);}).catch(function(){}); }
    function connect(){
      if(es){ es.close(); es=null; }
      poll();
      try {
        es=new EventSource(apiUrl('events'));
        es.onmessage=function(ev){ try{ show(JSON.parse(ev.data)); }catch(e){} };
        es.onerror=function(){};
      } catch(e){}
    }
    function setTimer(){
      var v=prompt('倒计时分钟数（1-180）','10');
      if(v===null) return;
      var m=parseInt(v,10);
      if(!(m>0)) return;
      fetch('/api/settimer?minutes='+encodeURIComponent(m)).then(handleAuth).then(function(s){if(s) show(s);}).catch(function(){});
    }
    (function(){
      var pad=document.getElementById('pad');
      if(!pad) return;
      var last=0;
      function send(ev,on){
        var r=pad.getBoundingClientRect();
        var x=Math.max(0,Math.min(1,(ev.clientX-r.left)/r.width));
        var y=Math.max(0,Math.min(1,(ev.clientY-r.top)/r.height));
        if(!paired) return;
        fetch('/api/pointer?x='+x.toFixed(3)+'&y='+y.toFixed(3)+'&on='+(on?'1':'0')).catch(function(){});
      }
      pad.addEventListener('pointerdown',function(ev){ ev.preventDefault(); pad.classList.add('active'); try{pad.setPointerCapture(ev.pointerId);}catch(e){} send(ev,true); });
      pad.addEventListener('pointermove',function(ev){ if(!pad.classList.contains('active')) return; ev.preventDefault(); var now=Date.now(); if(now-last<45) return; last=now; send(ev,true); });
      function end(ev){ if(!pad.classList.contains('active')) return; pad.classList.remove('active'); send(ev,false); }
      pad.addEventListener('pointerup',end);
      pad.addEventListener('pointercancel',end);
      pad.addEventListener('pointerleave',function(ev){ if(pad.classList.contains('active')) { pad.classList.remove('active'); send(ev,false); } });
    })();
    function init(){
      if(!paired && K){ pairWith(K).catch(function(err){ showPair(); showPairErr(err); }); }
      else if(paired){ showControl(); }
      else { showPair(); }
    }
    init();
    </script></body></html>
    """
}
