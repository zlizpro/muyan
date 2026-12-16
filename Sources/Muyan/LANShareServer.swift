import Foundation
import Network

/// Ephemeral LAN share server: serves one self-contained HTML deck under a
/// random token path, bound to all interfaces. Read-only, single-purpose,
/// no directory listing. Stop via `stop()` (or when the app closes).
private final class PortBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value: UInt16 = 0
    func set(_ v: UInt16) { lock.lock(); value = v; lock.unlock() }
    func get() -> UInt16 { lock.lock(); defer { lock.unlock() }; return value }
}

/// Thread-safe slide state for shared viewer follow-sync.
final class LANShareState: @unchecked Sendable {
    private let lock = NSLock()
    private var index = 0
    func update(_ i: Int) { lock.lock(); index = max(0, i); lock.unlock() }
    func json() -> String {
        lock.lock()
        let i = index
        lock.unlock()
        return "{\"index\":\(i)}"
    }
}

final class LANShareServer: @unchecked Sendable {
    enum ShareError: LocalizedError {
        case startFailed
        var errorDescription: String? { "LAN share failed to start" }
    }

    private let queue = DispatchQueue(label: "dev.muyan.lanshare")
    private let html: Data
    private let token: String
    private var listener: NWListener?
    private var connections: [ObjectIdentifier: NWConnection] = [:]
    private var viewers: [String: Date] = [:]
    private let maxConnections = 24
    /// Optional live slide state provider (JSON, e.g. `{"index":2}`).
    var stateProvider: (() -> String)?

    /// Inject the follow-presenter poll loop, pause/manual toggle and viewer
    /// count badge into a standalone HTML page.
    static func injectFollowSync(html: String) -> String {
        let script = """
        <script>
        (function(){
          var viewerId = 'v' + Math.random().toString(36).slice(2) + Date.now().toString(36);
          var following = true;
          var latest = null;
          var last = -1;
          var btn = document.createElement('button');
          btn.id = 'muyan-follow-toggle';
          btn.type = 'button';
          btn.style.cssText = 'position:fixed;right:14px;bottom:14px;z-index:99999;padding:10px 14px;border-radius:10px;border:1px solid rgba(127,127,127,.45);background:rgba(20,20,20,.82);color:#fff;font:14px -apple-system,system-ui,sans-serif;cursor:pointer;box-shadow:0 2px 12px rgba(0,0,0,.25);';
          function label() {
            var t = following ? '跟随主讲：开' : '已暂停 · 点击跟随';
            if (latest && typeof latest.viewers === 'number') t += ' · 观看 ' + latest.viewers + ' 人';
            btn.textContent = t;
          }
          btn.addEventListener('click', function(){
            following = !following;
            if (following && latest) apply(latest);
            label();
          });
          function addButton() { if (!document.body.contains(btn)) document.body.appendChild(btn); label(); }
          if (document.readyState === 'complete') addButton(); else window.addEventListener('load', addButton);
          function apply(d) {
            if (!d || typeof d.index !== 'number') return;
            if (!following) return;
            if (window.Reveal && Reveal.isReady && Reveal.isReady()) {
              var cur = Reveal.getIndices().h || 0;
              if (cur !== d.index) Reveal.slide(d.index, 0);
            }
            last = d.index;
          }
          function poll() {
            fetch('state?id=' + encodeURIComponent(viewerId) + '&_=' + Date.now(), { cache: 'no-store' })
              .then(function(r){ return r.ok ? r.json() : null; })
              .then(function(d){
                if (d) { latest = d; apply(d); label(); }
              }).catch(function(){}).finally(function(){ setTimeout(poll, 1000); });
          }
          var sx = 0, sy = 0, st = 0;
          document.addEventListener('touchstart', function(e){
            if (!e.touches || !e.touches.length) return;
            sx = e.touches[0].clientX; sy = e.touches[0].clientY; st = Date.now();
          }, { passive: true });
          document.addEventListener('touchend', function(e){
            if (!e.changedTouches || !e.changedTouches.length) return;
            var dx = e.changedTouches[0].clientX - sx;
            var dy = e.changedTouches[0].clientY - sy;
            if (Date.now() - st > 800 || Math.abs(dx) < 50 || Math.abs(dx) < Math.abs(dy)) return;
            if (!(window.Reveal && Reveal.isReady && Reveal.isReady())) return;
            following = false; label();
            if (dx < 0) Reveal.next(); else Reveal.prev();
          }, { passive: true });
          if (document.readyState === 'complete') poll(); else window.addEventListener('load', poll);
        })();
        </script>
        """
        if let r = html.range(of: "</body>", options: .backwards) {
            var copy = html
            copy.insert(contentsOf: script, at: r.lowerBound)
            return copy
        }
        return html + script
    }

    init(html: Data, token: String? = nil) {
        self.html = html
        self.token = token ?? (UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
            + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased())
    }

    /// Starts on an ephemeral port and returns (port, path token).
    func start() throws -> (port: UInt16, token: String) {
        stop()
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        let listener = try NWListener(using: params)
        let sem = DispatchSemaphore(value: 0)
        let portBox = PortBox()
        listener.stateUpdateHandler = { state in
            if case .ready = state {
                portBox.set(listener.port?.rawValue ?? 0)
                sem.signal()
            } else if case .failed = state {
                sem.signal()
            }
        }
        listener.newConnectionHandler = { [weak self] conn in self?.handle(conn) }
        listener.start(queue: queue)
        let ready = sem.wait(timeout: .now() + 5) == .success
        let boundPort = portBox.get()
        if !ready || boundPort == 0 {
            listener.cancel()
            throw ShareError.startFailed
        }
        self.listener = listener
        return (boundPort, token)
    }

    func stop() {
        listener?.cancel()
        listener = nil
        queue.sync {
            connections.values.forEach { $0.cancel() }
            connections.removeAll()
        }
    }

    private func handle(_ conn: NWConnection) {
        queue.async { [weak self] in
            guard let self else { conn.cancel(); return }
            if self.connections.count >= self.maxConnections { conn.cancel(); return }
            let key = ObjectIdentifier(conn)
            self.connections[key] = conn
            conn.stateUpdateHandler = { [weak self] state in
                if case .cancelled = state { self?.queue.async { self?.connections.removeValue(forKey: key) } }
                if case .failed = state { self?.queue.async { self?.connections.removeValue(forKey: key) } }
            }
            conn.start(queue: self.queue)
            conn.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] data, _, _, _ in
                guard let self else { conn.cancel(); return }
                let request = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                let firstLine = request.components(separatedBy: "\r\n").first ?? ""
                let parts = firstLine.split(separator: " ")
                let method = parts.count >= 1 ? String(parts[0]) : ""
                let rawPath = parts.count >= 2 ? String(parts[1]) : "/"
                let path = rawPath.components(separatedBy: "?").first ?? "/"
                let methodOK = method == "GET" || method == "HEAD"
                let isState = methodOK && (path == "/s/\(self.token)/state" || path == "/s/\(self.token)/state/")
                let ok = methodOK && (path == "/s/\(self.token)" || path == "/s/\(self.token)/")
                let response: Data
                if isState {
                    var queryID = ""
                    if let q = rawPath.components(separatedBy: "?").dropFirst().first {
                        for pair in q.components(separatedBy: "&") {
                            let parts = pair.components(separatedBy: "=")
                            if parts.count == 2, parts[0] == "id" {
                                queryID = String(parts[1].prefix(64))
                            }
                        }
                    }
                    let now = Date()
                    if !queryID.isEmpty { self.viewers[queryID] = now }
                    self.viewers = self.viewers.filter { now.timeIntervalSince($0.value) < 12 }
                    var json = self.stateProvider?() ?? "{}"
                    if json.hasSuffix("}") {
                        json.removeLast()
                        json += ",\"viewers\":\(self.viewers.count)}"
                    }
                    let body = Data(json.utf8)
                    let head = "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
                    conn.send(content: Data(head.utf8) + body, completion: .contentProcessed { _ in conn.cancel() })
                    return
                }
                if methodOK && !ok {
                    let body = Data("Not Found\n".utf8)
                    let head = "HTTP/1.1 404 Not Found\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
                    response = Data(head.utf8) + body
                } else if ok {
                    let head = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(self.html.count)\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nX-Robots-Tag: noindex, nofollow\r\nX-Content-Type-Options: nosniff\r\nConnection: close\r\n\r\n"
                    response = Data(head.utf8) + self.html
                } else {
                    let body = Data("Not Found\n".utf8)
                    let head = "HTTP/1.1 404 Not Found\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
                    response = Data(head.utf8) + body
                }
                conn.send(content: response, completion: .contentProcessed { _ in
                    conn.cancel()
                })
            }
        }
    }

    static func localIPv4Addresses() -> [String] {
        var addrs: [String] = []
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0 else { return [] }
        defer { freeifaddrs(ifaddr) }
        var ptr = ifaddr
        while let p = ptr {
            let interface = p.pointee
            if let sa = interface.ifa_addr, sa.pointee.sa_family == UInt8(AF_INET) {
                let name = String(cString: interface.ifa_name)
                if name.hasPrefix("en") || name.hasPrefix("bridge") {
                    var addr = sa.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                    var buf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(sa, socklen_t(sa.pointee.sa_len), &buf, socklen_t(buf.count), nil, 0, NI_NUMERICHOST) == 0 {
                        let ip = String(cString: buf)
                        if !ip.isEmpty && !ip.hasPrefix("169.254") && !addrs.contains(ip) { addrs.append(ip) }
                    }
                }
            }
            ptr = interface.ifa_next
        }
        return addrs
    }
}
