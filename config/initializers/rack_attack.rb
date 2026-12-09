# React app (API) and ERB desktop pages log in/sign up on different paths: limit both
THROTTLED_LOGIN_PATHS = %w[/api/v1/login /login].freeze
THROTTLED_SIGNUP_PATHS = %w[/api/v1/signup /signup].freeze

Rack::Attack.safelist("allow from localhost") do |req|
  # Requests are allowed if the return value is truthy
  "127.0.0.1" == req.ip || "::1" == req.ip
end
# Block suspicious requests for '/etc/password' or wordpress specific paths.
# After 3 blocked requests in 10 minutes, block all requests from that IP for 5 minutes.
Rack::Attack.blocklist("fail2ban pentesters") do |req|
  # `filter` returns truthy value if request fails, or if it's from a previously banned IP
  # so the request is blocked
  Rack::Attack::Fail2Ban.filter("pentesters-#{req.ip}", maxretry: 3, findtime: 10.minutes, bantime: 5.minutes) do
    # The count for the IP is incremented if the return value is truthy
    CGI.unescape(req.query_string) =~ %r{/etc/passwd} ||
      req.path.include?("/etc/passwd") ||
      req.path.include?("wp-admin") ||
      req.path.include?("wp-login")
  end
end
# Blocks bruteforcing
Rack::Attack.blocklist("allow2ban login scrapers") do |req|
  Rack::Attack::Allow2Ban.filter(req.ip, maxretry: 50, findtime: 1.minute, bantime: 1.hour) do
    # The count for the IP is incremented if the return value is truthy.
    req.post? && THROTTLED_LOGIN_PATHS.include?(req.path)
  end
end
## limiting logins
Rack::Attack.throttle("logins/ip", limit: 5, period: 60) do |req|
  req.ip if req.post? && THROTTLED_LOGIN_PATHS.include?(req.path)
end
Rack::Attack.throttle("logins/ip_hourly", limit: 20, period: 1.hour) do |req|
  req.ip if req.post? && THROTTLED_LOGIN_PATHS.include?(req.path)
end
## limiting signups
Rack::Attack.throttle("signups/ip", limit: 5, period: 1.hour) do |req|
  req.ip if req.post? && THROTTLED_SIGNUP_PATHS.include?(req.path)
end

Rack::Attack.throttle("requests by ip", limit: 300, period: 5.minutes) do |request|
  request.ip
end
