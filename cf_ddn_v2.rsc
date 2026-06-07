#########################################################################
#         ==================================================            #
#         $ Mikrotik RouterOS update script for CloudFlare $            #
#         ==================================================            #
#              Credits for Samuel Tegenfeldt, CC BY-SA 3.0              #
#                        Modified by kiler129                           #
#                        Modified by viritt                             #
#                        Modified by hscpro                             #
#########################################################################

################# 程序配置信息 #################
#调试信息 true/false
:local CFDebug "false"
#IPV4使用的接口
:local WANInterface4 "wan"
#IPV6使用的接口
:local WANInterface6 "wan"
#IPV6后缀（"::"解析到RouterOS;可填写局域网内LAN固定后缀解析到内网某个设备,）
:local LANipv6end "::"


#域名过期时间 TTL
:local CFttl "120"

#CloudFlare账号与APIKEY
:local CFemail "izhangxm@gmail.com"
:local CFtkn "65669446c02fcf38ae25d291b34ba509e31f8"
:local CFzoneid "50e1b854041d9060e8179b6dfce96c0e"

#IPv4子域名
:local CFdomain "xiaohei.makaflow.com"
:local CFdomainid "fb530d94c7bbe8a3b613bc7c1c86318f"
#双栈IPv6域名ID
:local CFdomainid46 "5fc1048f191453870eb0ad98c3355f26"
#IPv6子域名 true/false

:local CFdomain6 "xiaoheiv6.makaflow.com"
:local CFdomainid6 "4841f9777075dcd856a411cbddc03f32"


################# 内部变量 #################
#ipv4
:local currentIP ""
:local resolvedIP ""
:local WANip ""
#ipv6
:local currentIP6 ""
:local resolvedIP6 ""
:local WANip6 ""
:local switchv6 "true"
################# 解析和设置IP变量 #################

#function for geting pulic ipv4 address
:local getPulicIPv4 do={
    # $getPulicIPv4 "ipv4interfacename"
    :local retIP
    :set retIP [/ip address get [/ip address find interface=$1 ] address];
    :set retIP [:pick $retIP 0 [:find $retIP "/"]];
    :return $retIP
}

#function for geting pulic ipv6 address
:local getPublicIPv6 do={
    # $getPulicIPv6 "ipv6interfacename"
    :local retIP false
    :if ([/ipv6 dhcp-client get [find interface=$1] status] = "bound") do={
        :if ([/ipv6 dhcp-client get [find interface=$1 status=bound] prefix] != "true") do={
            :set retIP [/ipv6 dhcp-client get [find interface=$1 status=bound] address];
            :set retIP [:pick $retIP 0 [:find $retIP ", "]];
        };
    }
    :return $retIP
}
:local updateIPv4DNS do={
    # $updateIPv4DNS email="" token="dd" domain="" ip="" ttl=120 
    :local CFurl4
    # https://api.cloudflare.com/client/v4/zones/zone_identifier/dns_records/identifier

    /tool fetch http-method=put mode=https url="$CFurl4" http-header-field="X-Auth-Email:$CFemail,X-Auth-Key:$CFtkn,content-type:application/json" as-value output=user http-data="{\"type\":\"A\",\"name\":\"$CFdomain\",\"content\":\"$WANip\",\"ttl\":$ttl,\"proxied\":false}" 
    
}
:local CFAPI do={
    # $CFAPI method="get" mode="https" url="" email="" token=""
    :global JSONLoads
    :local retValue false
    :set retValue ($JSONLoads [/tool fetch http-method=$method mode=$mode url=$url http-header-field="X-Auth-Email:$email,X-Auth-Key:$token,content-type:application/json" output=user as-value]->"data")
    :return $retValue
}
:local CFdnsrecordsurl "https://api.cloudflare.com/client/v4/zones/$CFzoneid/dns_records"

# 检查全局变量中是否存在CFDNSRECORDS
:global CFDNSRECORDS
:if (!any $CFDNSRECORDS) do={
    :set CFDNSRECORDS [$CFAPI method="get" mode="https" url=$CFdnsrecordsurl email=$CFemail token=$CFtkn]
}
:put $CFDNSRECORDS


# :put [$getDNSRecords CFemail="izhangxm@gmail.com" CFtkn="65669446c02fcf38ae25d291b34ba509e31f8"]
# :put [/file get "tmp.json" contents]
# ([/tool fetch http-method=get mode=https url="https://api.cloudflare.com/client/v4/zones/50e1b854041d9060e8179b6dfce96c0e/dns_records"  http-header-field="X-Auth-Email:izhangxm@gmail.com,X-Auth-Key:65669446c02fcf38ae25d291b34ba509e31f8,content-type:application/json" output=user as-value]->"data")

curl --request GET \
  --url https://api.cloudflare.com/client/v4/zones/50e1b854041d9060e8179b6dfce96c0e/dns_records \
  --header 'Content-Type: application/json' \
  --header 'X-Auth-Email: izhangxm@gmail.com'\
  --header 'X-Auth-Key: 65669446c02fcf38ae25d291b34ba509e31f8'


:put ([$JSONLoads $a]->"result"->0)

################# 生成 CloudFlare API 链接 (v4) #################
#IPv4
:local CFurl4 "https://api.cloudflare.com/client/v4/zones/$CFzoneid/dns_records/$CFdomainid"
#IPv6
:local CFurl46 "https://api.cloudflare.com/client/v4/zones/"
:local CFurl6 "https://api.cloudflare.com/client/v4/zones/"
:if ($switchv6 = "true") do={
    :set CFurl46 ($CFurl46 . "$CFzoneid/dns_records/$CFdomainid46");
    :set CFurl6 ($CFurl6 . "$CFzoneid/dns_records/$CFdomainid6");
};

################# 将调试信息写入日志 #################
:if ($CFDebug = "true") do={
    :log info ("CF: 调试模式打开")
    :log info ("CF: 解析域名 $CFdomain")
    :log info ("CF: 域名解析IPv4 $resolvedIP")
    :log info ("CF: 当前公网IPv4 $WANip")
    :log info ("CF: 使用的API地址v4 $CFurl4&content=$WANip")
    :if ($switchv6 = "true") do={
        :log info ("CF: 域名解析IPv6 $resolvedIP6")
        :log info ("CF: 当前公网IPv6 $WANip6")
        :log info ("CF: 使用的API地址v6 $CFurl6&content=$WANip")
    }
    #:put "Get CFdomainid: curl -X GET \"https://api.cloudflare.com/client/v4/zones/$CFzoneid/dns_records\" -H \"X-Auth-Email: $CFemail\" -H \"X-Auth-Key: $CFtkn\" -H \"Content-Type: application/json\""
};

################# IPv4比较和更新域名记录 #################
:if ($resolvedIP != $WANip) do={
    :log info ("CF: 正在更新 IPv4 解析地址 $CFdomain = $WANip")
    :put "/tool fetch http-method=put mode=https url=\"$CFurl4\" http-header-field=\"X-Auth-Email:$CFemail,X-Auth-Key:$CFtkn,content-type:application/json\" as-value output=user"
    :put "{\"type\":\"A\",\"name\":\"$CFdomain\",\"content\":\"$WANip\",\"ttl\":$CFttl,\"proxied\":false}"

    /tool fetch http-method=put mode=https url="$CFurl4" http-header-field="X-Auth-Email:$CFemail,X-Auth-Key:$CFtkn,content-type:application/json" as-value output=user http-data="{\"type\":\"A\",\"name\":\"$CFdomain\",\"content\":\"$WANip\",\"ttl\":$CFttl,\"proxied\":false}"
    /ip dns cache flush
} else={
    :put "CF: IPv4公网地址与解析的地址匹配无需更新！"
}

################# IPv6比较和更新域名记录 #################
:if ($switchv6 = "true") do={
    :if ($resolvedIP6 != $WANip6) do={
        #双栈
        :log info ("CF: 正在更新 IPv6 解析地址 $CFdomain = $WANip6")
        :put "/tool fetch http-method=put mode=https url=\"$CFurl46\" http-header-field=\"X-Auth-Email:$CFemail,X-Auth-Key:$CFtkn,content-type:application/json\" as-value output=user http-data="
        :put "{\"type\":\"AAAA\",\"name\":\"$CFdomain\",\"content\":\"$WANip6\",\"ttl\":$CFttl,\"proxied\":false}"

        /tool fetch http-method=put mode=https url="$CFurl46" http-header-field="X-Auth-Email:$CFemail,X-Auth-Key:$CFtkn,content-type:application/json" as-value output=user http-data="{\"type\":\"AAAA\",\"name\":\"$CFdomain\",\"content\":\"$WANip6\",\"ttl\":$CFttl,\"proxied\":false}"

        #单IPv6域名
        :log info ("CF: 正在更新 IPv6 解析地址 $CFdomain6 = $WANip6")
        :put "/tool fetch http-method=put mode=https url=\"$CFurl6\" http-header-field=\"X-Auth-Email:$CFemail,X-Auth-Key:$CFtkn,content-type:application/json\" as-value output=user"
        :put "{\"type\":\"AAAA\",\"name\":\"$CFdomain6\",\"content\":\"$WANip6\",\"ttl\":$CFttl,\"proxied\":false}"

        /tool fetch http-method=put mode=https url="$CFurl6" http-header-field="X-Auth-Email:$CFemail,X-Auth-Key:$CFtkn,content-type:application/json" as-value output=user http-data="{\"type\":\"AAAA\",\"name\":\"$CFdomain6\",\"content\":\"$WANip6\",\"ttl\":$CFttl,\"proxied\":false}"
        /ip dns cache flush
    } else={
        :put "CF: IPv6公网地址与解析的地址匹配无需更新!"
    }
}
