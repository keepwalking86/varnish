vcl 4.0;
import directors;
# Default backend definition. Set this to point to your content server.
backend default { .host = "localhost"; .port = "8080"; }


sub vcl_init {
    new bar = directors.round_robin();
    bar.add_backend(default);
}

sub vcl_recv {
    # Bỏ cookie để không ảnh hưởng cache
    unset req.http.cookie;

    # Nếu là robots.txt thì bỏ qua cache, chuyển thẳng backend
    if (req.url == "/robots.txt") {
        return (pass);
    }

    # Gán backend round-robin
    set req.backend_hint = bar.backend();

    # Chỉ cache GET
    if (req.method == "GET") {
        return (hash);
    }
}


sub vcl_backend_response {

  // Cache tiles for 3 years
  set beresp.ttl = 3y;

  // Remove all cookies
  unset beresp.http.set-cookie;
  unset beresp.http.cookie;

}

sub vcl_deliver {


  if (obj.hits > 0) {
    set resp.http.X-Cache_v = "HIT";
  } else {
    set resp.http.X-Cache_v = "MISS";
  }
}

# Use the request URL as the cache key.
# This means that requests for the same path from different Host headers
# (e.g. https://a.tile/1/1/1.png and https://b.tile/1/1/1.png)
# will share the same cached object.
# Advantage: saves storage and bandwidth when multiple domains serve
# identical tile data.
sub vcl_hash {
    hash_data(req.url);
    return (lookup);
}
