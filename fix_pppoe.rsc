:local Debug true

# 一个可以ping通的服务器IP地址
:local dstHost "223.5.5.5"
:local wanname "pppoe-out"


:local makaput do={
    if ($2 = true) do={
        :put "FixPPPOE:$1"
        :log info ("FixPPPOE:$1")
    }
}


# 初始化计数器变量
:global failt
:if (!any $failt) do={
    :global failt 0
}

:local rest [/tool ping address=$dstHost count=1 as-value ]
:local rettime [:tostr ($rest->"time")]

# 失败的话 计数器加1 成功就清零
:if ($rettime = "") do={
    :set failt ($failt+1)
} else={
    :set failt 0
}

# 失败3次就重启
:if ($failt > 3) do={
    $makaput "re-enable pppoe" true
    :local pppoe ([/interface get [/interface find type=$wanname ]]->"name")
    /interface disable $pppoe
    :delay 3s
    /interface enable $pppoe
    :global failt 0
    $makaput ("fixed $pppoe") true
}


