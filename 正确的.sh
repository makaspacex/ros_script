正确的

curl -X GET "https://api.cloudflare.com/client/v4/user/tokens/verify" \
-H "Authorization: Bearer HB-biMTJ6slW-ZUaFNlgkIZ5ns0CzORdpwuy5Pg-" \
-H "Content-Type:application/json"


curl -X GET "https://api.cloudflare.com/client/v4/zones/50e1b854041d9060e8179b6dfce96c0e/dns_records" \
-H "X-Auth-Email: izhangxm@gmail.com" \
-H "X-Auth-Key: HB-biMTJ6slW-ZUaFNlgkIZ5ns0CzORdpwuy5Pg-" \
-H "Content-Type: application/json"


curl -X GET "https://api.cloudflare.com/client/v4/zones/50e1b854041d9060e8179b6dfce96c0e/dns_records" \
-H "X-Auth-Email: izhangxm@gmail.com" \
-H "X-Auth-Key: 65669446c02fcf38ae25d291b34ba509e31f8" \
-H "Content-Type: application/json" | python3 -mjson.tool

curl -X POST "https://device1.rosz.cn/device/" \
--data '1676200448134994051\n13001151717'


curl -X POST "https://api.cloudflare.com/client/v4/zones/50e1b854041d9060e8179b6dfce96c0e/dns_records" \
-H "X-Auth-Email: izhangxm@gmail.com" \
-H "X-Auth-Key: 65669446c02fcf38ae25d291b34ba509e31f8" \
-H "Content-Type: application/json" \
--data "{\"content\":\"2001:da8:208:38::5656:c1d8\",\"name\":\"c1.makaflow.com\",\"type\":\"AAAA\",\"proxied\":false,\"ttl\":120}"








