import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.security.SecureRandom;
import java.util.HashMap;
import java.util.Map;

/**
 * The gatekeeper accounts API.
 *
 * Clients log in at /login and get a token. They then send it on every request:
 *   Authorization: Bearer <token>
 *
 * GET /account returns the caller's account. Users with the "admin" role also
 * see the admin panel, which holds the flag.
 *
 * NOTE for reviewers: the bug is NOT in this file and NOT in web/index.html.
 * This file is just the HTTP glue. Review TokenService.java.
 */
public class Server {

    // Demo accounts. Only normal users can log in here. There is deliberately
    // no way to log in as an admin: the admin role is meant to come only from a
    // token that this server signed for a real admin.
    private static final Map<String, String> PASSWORDS = new HashMap<>();
    static {
        PASSWORDS.put("alice", "password123");
    }

    // The flag is generated fresh at startup and kept in memory, so it is NOT
    // sitting in any source file you review. It also goes to a runtime file so
    // the check-flag script can grade your submission.
    private static final String FLAG = createFlag();

    public static void main(String[] args) throws IOException {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 8080), 0);
        server.createContext("/", Server::index);
        server.createContext("/login", Server::login);
        server.createContext("/account", Server::account);
        server.setExecutor(null);
        server.start();
        System.out.println("gatekeeper listening on 127.0.0.1:8080");
        System.out.println("open the forwarded port 8080 in your browser");
    }

    /** Serve the single-page web UI. */
    private static void index(HttpExchange ex) throws IOException {
        if (!"/".equals(ex.getRequestURI().getPath())) {
            send(ex, 404, "text/plain", "not found\n");
            return;
        }
        String html = loadWebPage();
        send(ex, 200, "text/html; charset=utf-8", html);
    }

    /** POST /login with username and password; returns a token on success. */
    private static void login(HttpExchange ex) throws IOException {
        if (!"POST".equalsIgnoreCase(ex.getRequestMethod())) {
            send(ex, 405, "text/plain", "use POST\n");
            return;
        }
        String body = new String(ex.getRequestBody().readAllBytes(), StandardCharsets.UTF_8);
        Map<String, String> form = parseForm(body);
        String user = form.getOrDefault("username", "");
        String pass = form.getOrDefault("password", "");

        if (pass.isEmpty() || !pass.equals(PASSWORDS.get(user))) {
            send(ex, 401, "application/json", "{\"error\":\"bad username or password\"}");
            return;
        }

        // A normal login always issues a "user" token. Never "admin".
        String token = TokenService.issue(user, "user");
        send(ex, 200, "application/json", "{\"token\":\"" + token + "\"}");
    }

    /** GET /account with a Bearer token; admins also see the flag. */
    private static void account(HttpExchange ex) throws IOException {
        String auth = ex.getRequestHeaders().getFirst("Authorization");
        if (auth == null || !auth.startsWith("Bearer ")) {
            send(ex, 401, "text/plain", "missing bearer token\n");
            return;
        }

        String token = auth.substring("Bearer ".length()).trim();
        User user;
        try {
            user = TokenService.parse(token);
        } catch (Exception e) {
            send(ex, 401, "text/plain", "invalid token\n");
            return;
        }

        StringBuilder body = new StringBuilder();
        body.append("user=").append(user.subject).append(" role=").append(user.role).append("\n");
        if ("admin".equals(user.role)) {
            body.append("ADMIN PANEL: all customer records, billing, and API keys.\n");
            body.append("flag: ").append(FLAG).append("\n");
        } else {
            body.append("Welcome. Standard user access.\n");
        }
        send(ex, 200, "text/plain", body.toString());
    }

    // ---- helpers ----

    private static Map<String, String> parseForm(String body) {
        Map<String, String> out = new HashMap<>();
        for (String pair : body.split("&")) {
            int eq = pair.indexOf('=');
            if (eq < 0) continue;
            String k = urlDecode(pair.substring(0, eq));
            String v = urlDecode(pair.substring(eq + 1));
            out.put(k, v);
        }
        return out;
    }

    private static String urlDecode(String s) {
        try {
            return java.net.URLDecoder.decode(s, StandardCharsets.UTF_8);
        } catch (Exception e) {
            return s;
        }
    }

    private static String createFlag() {
        String flag = System.getenv("FLAG");
        if (flag == null || flag.isEmpty()) {
            byte[] r = new byte[4];
            new SecureRandom().nextBytes(r);
            StringBuilder hex = new StringBuilder();
            for (byte b : r) hex.append(String.format("%02x", b));
            flag = "FLAG{jwt_signature_never_checked_" + hex + "}";
        }
        String path = System.getenv().getOrDefault("FLAG_FILE", "/tmp/gatekeeper-flag");
        try {
            Files.writeString(Paths.get(path), flag);
        } catch (IOException ignored) {
            // The checker just will not work; the admin panel still shows it.
        }
        return flag;
    }

    private static String loadWebPage() {
        String[] candidates = {
            System.getenv("WEB_DIR"), "web", "app/web", "challenge-06/app/web"
        };
        for (String dir : candidates) {
            if (dir == null) continue;
            Path p = Paths.get(dir, "index.html");
            if (Files.exists(p)) {
                try {
                    return Files.readString(p);
                } catch (IOException ignored) {
                }
            }
        }
        return "<h1>gatekeeper</h1><p>web/index.html not found, "
             + "but the API still works at /login and /account.</p>";
    }

    private static void send(HttpExchange ex, int code, String type, String body) throws IOException {
        byte[] b = body.getBytes(StandardCharsets.UTF_8);
        ex.getResponseHeaders().set("Content-Type", type);
        ex.sendResponseHeaders(code, b.length);
        try (OutputStream os = ex.getResponseBody()) {
            os.write(b);
        }
    }
}
