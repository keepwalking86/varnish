vcl 4.0;          # or vcl 4.1
import directors;

# ----------------------
# Backend definitions
# ----------------------
backend backend1 {
    .host = "127.0.0.1";
    .port = "8080";
}

backend backend2 {
    .host = "127.0.0.1";
    .port = "8081";
}

# Round-robin director for load balancing
sub vcl_init {
    new rr = directors.round_robin();
    rr.add_backend(backend1);
    rr.add_backend(backend2);
}

# ----------------------
# Hash key
# ----------------------
sub vcl_hash {
    # Strip query string and use only path for cache key
    hash_data(regsub(req.url, "\?.*$", ""));
    return (lookup);
}

# ----------------------
# Handle client requests
# ----------------------
sub vcl_recv {
    # Only GET/HEAD requests are cached
    if (req.method != "GET" && req.method != "HEAD") {
        return (pass);
    }

    # Assign backend via round-robin
    set req.backend_hint = rr.backend();

    # Remove cookies to maximize cache sharing
    unset req.http.cookie;

    # Strip query string for static tiles
    if (req.url ~ "\?.*$") {
        set req.url = regsub(req.url, "\?.*$", "");
    }

    # Do not cache dynamic endpoints
    if (req.url == "/status" || req.url == "/robots.txt") {
        return (pass);
    }

    return (hash);
}

# ----------------------
# Handle backend responses
# ----------------------
sub vcl_backend_response {
    # Do not cache 404 or 5xx responses
    if (beresp.status == 404 || beresp.status >= 500) {
        set beresp.ttl = 0s;
        return (deliver);
    }

    # Cache static tiles, styles, sprites
    if (bereq.url ~ "\.(pbf|mvt|png|jpg|jpeg|webp|json|style|sprite.*)$") {
        set beresp.ttl   = 24h;   # cache duration, adjust as needed
        set beresp.grace = 1h;    # serve stale if backend is slow
        unset beresp.http.set-cookie;
        unset beresp.http.cookie;
    } else {
        # Do not cache dynamic content
        set beresp.ttl = 0s;
    }
}

# ----------------------
# Deliver response to client
# ----------------------
sub vcl_deliver {
    # Add debug header
    if (obj.hits > 0) {
        set resp.http.X-Cache = "HIT";
    } else {
        set resp.http.X-Cache = "MISS";
    }
}
