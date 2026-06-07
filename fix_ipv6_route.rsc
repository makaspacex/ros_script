
:local Debug true
# 一个可以ping通的服务器IPv6地址
:local dstHost "2001:da8:208:100::115"
:local wanname "wan"

:local makaput do={
    if ($2 = true) do={
        :put "Fix:$1"
        :log info ("Fix:$1")
    }
}

:local getPublicIPv6 do={
    # $getPulicIPv6 "ipv6interfacename"
    :local retIP false
    :if ([/ipv6 dhcp-client get [find interface=$1] status] = "bound") do={
        :local dhcpprefix [:tostr [/ipv6 dhcp-client get [find interface=$1 status=bound] prefix]];
        :local dhcpaddress [:tostr [/ipv6 dhcp-client get [find interface=$1 status=bound] address]];
        :if ($dhcpaddress != "" ) do={
            :set retIP [:pick $dhcpaddress 0 [:find $dhcpaddress ", "]];
        } else={
            :set retIP [/ipv6/address get [find interface=$1 global ] address];
            :set retIP [:pick $retIP 0 [:find $retIP "/"]];
        }
    }
    :return $retIP
}

:local pubv6 $getPublicIPv6 $wanname
:if ($pubv6 != false) do={
    # 脚本执行
    :local gatewayLen [:len ([/ipv6/route get [find dst-address="::/0" dhcp]]->"gateway")]
    :if ($gatewayLen < 26) do={
        :local rest [/tool ping address=$dstHost count=1 as-value ]
        $makaput $rest $Debug
        :local rettime [:tostr ($rest->"time")]
        $makaput $rettime $Debug

        :if ($rettime = "") do={
            /ipv6/dhcp-client/disable numbers=wan
            :delay 1s
            /ipv6/dhcp-client/enable  numbers=wan
            :log info "fixed gateway route"
        } else={
            $makaput "yes" $Debug
        }
    }

} else={
    $makaput "no ipv6" $Debug
}


