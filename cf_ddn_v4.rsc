#########################################################################
#         ==================================================            #
#         $ Mikrotik RouterOS update script for CloudFlare $            #
#         ==================================================            #
#              Credits for Samuel Tegenfeldt, CC BY-SA 3.0              #
#                        Modified by kiler129                           #
#                        Modified by viritt                             #
#                        Modified by hscpro                             #
#                        Modified by makaflow（tested on v7.11.2）       #
#########################################################################

#----------------------- configuration  start ---------------------
# 1/4 debug switch true/false. 
:local CFDebug true

# 2/4 interface config
:local WANInterface4 "wan"
:local WANInterface6 "wan"

# 3/4 CloudFlare settings
:local CFemail "izhangxm@gmail.com"
:local CFtkn "65669446c02fcf38ae25d291b34ba509e31f8"
:local CFzoneid "50e1b854041d9060e8179b6dfce96c0e"
:local CFttl 60

# 4/4 domain config
:local CFdomain "xiaohei.makaflow.com"
:local CFdomain6 "xiaoheiv6.makaflow.com"
#----------------------- configuration  end ---------------------



# ↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓ no need to modify ↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓↓
#-----------------------------------------------------------------------
#-----------------------------------------------------------------------
#-----------------------------------------------------------------------
#-----------------------------------------------------------------------
#-----------------------------------------------------------------------
# ------------------------- internal variables ------------------------- 
# ipv4 domainid
:local CFdomainid false
# ipv46 domainid
:local CFdomainid46 false
# ipv6 domainid
:local CFdomainid6 false

# ipv4
:local resolvedIP false
:local WANip false
# ipv6
:local resolvedIP6 false
:local WANip6 false

:local scirptName "cf_ddns"


# ===========================    json parse related codes  ========================================
# codes from https://github.com/Winand/mikrotik-json-parser/tree/master
{
:global fJParsePrint
:if (!any $fJParsePrint) do={ :global fJParsePrint do={
  :global JParseOut
  :local TempPath
  :global fJParsePrint

  :if ([:len $1] = 0) do={
    :set $1 "\$JParseOut"
    :set $2 $JParseOut
   }
   
  :foreach k,v in=$2 do={
    :if ([:typeof $k] = "str") do={
      :set k "\"$k\""
    }
    :set TempPath ($1. "->" . $k)
    :if ([:typeof $v] = "array") do={
      :if ([:len $v] > 0) do={
        $fJParsePrint $TempPath $v
      } else={
        :put "$TempPath = [] ($[:typeof $v])"
      }
    } else={
        :put "$TempPath = $v ($[:typeof $v])"
    }
  }
}}
:global fJParsePrintVar
:if (!any $fJParsePrintVar) do={ :global fJParsePrintVar do={
  :global JParseOut
  :local TempPath
  :global fJParsePrintVar
  :local fJParsePrintRet ""

  :if ([:len $1] = 0) do={
    :set $1 "\$JParseOut"
    :set $2 $JParseOut
   }
   
  :foreach k,v in=$2 do={
    :if ([:typeof $k] = "str") do={
      :set k "\"$k\""
    }
    :set TempPath ($1. "->" . $k)
    :if ($fJParsePrintRet != "") do={
      :set fJParsePrintRet ($fJParsePrintRet . "\r\n")
    }    
    :if ([:typeof $v] = "array") do={
      :if ([:len $v] > 0) do={
        :set fJParsePrintRet ($fJParsePrintRet . [$fJParsePrintVar $TempPath $v])
      } else={
        :set fJParsePrintRet ($fJParsePrintRet . "$TempPath = [] ($[:typeof $v])")
      }
    } else={
        :set fJParsePrintRet ($fJParsePrintRet . "$TempPath = $v ($[:typeof $v])")
    }
  }
  :return $fJParsePrintRet
}}
:global fJSkipWhitespace
:if (!any $fJSkipWhitespace) do={ :global fJSkipWhitespace do={
  :global Jpos
  :global JSONIn
  :global Jdebug
  :while ($Jpos < [:len $JSONIn] and ([:pick $JSONIn $Jpos] ~ "[ \r\n\t]")) do={
    :set Jpos ($Jpos + 1)
  }
  :if ($Jdebug) do={:put "fJSkipWhitespace: Jpos=$Jpos Char=$[:pick $JSONIn $Jpos]"}
}}
:global fJParse
:if (!any $fJParse) do={ :global fJParse do={
  :global Jpos
  :global JSONIn
  :global Jdebug
  :global fJSkipWhitespace
  :local Char

  :if (!$1) do={
    :set Jpos 0
   }
  
  $fJSkipWhitespace
  :set Char [:pick $JSONIn $Jpos]
  :if ($Jdebug) do={:put "fJParse: Jpos=$Jpos Char=$Char"}
  :if ($Char="{") do={
    :set Jpos ($Jpos + 1)
    :global fJParseObject
    :return [$fJParseObject]
  } else={
    :if ($Char="[") do={
      :set Jpos ($Jpos + 1)
      :global fJParseArray
      :return [$fJParseArray]
    } else={
      :if ($Char="\"") do={
        :set Jpos ($Jpos + 1)
        :global fJParseString
        :return [$fJParseString]
      } else={
        #:if ([:pick $JSONIn $Jpos ($Jpos+2)]~"^-\?[0-9]") do={
        :if ($Char~"[eE0-9.+-]") do={
          :global fJParseNumber
          :return [$fJParseNumber]
        } else={

          :if ($Char="n" and [:pick $JSONIn $Jpos ($Jpos+4)]="null") do={
            :set Jpos ($Jpos + 4)
            :return []
          } else={
            :if ($Char="t" and [:pick $JSONIn $Jpos ($Jpos+4)]="true") do={
              :set Jpos ($Jpos + 4)
              :return true
            } else={
              :if ($Char="f" and [:pick $JSONIn $Jpos ($Jpos+5)]="false") do={
                :set Jpos ($Jpos + 5)
                :return false
              } else={
                :put "Err.Raise 8732. No JSON object could be fJParseed"
                :set Jpos ($Jpos + 1)
                :return []
              }
            }
          }
        }
      }
    }
  }
}}

#-------------------------------- fJParseString ---------------------------------------------------------------
:global fJParseString
:if (!any $fJParseString) do={ :global fJParseString do={
  :global Jpos
  :global JSONIn
  :global Jdebug
  :global fUnicodeToUTF8
  :local Char
  :local StartIdx
  :local Char2
  :local TempString ""
  :local UTFCode
  :local Unicode

  :set StartIdx $Jpos
  :set Char [:pick $JSONIn $Jpos]
  :if ($Jdebug) do={:put "fJParseString: Jpos=$Jpos Char=$Char"}
  :while ($Jpos < [:len $JSONIn] and $Char != "\"") do={
    :if ($Char="\\") do={
      :set Char2 [:pick $JSONIn ($Jpos + 1)]
      :if ($Char2 = "u") do={
        :set UTFCode [:tonum "0x$[:pick $JSONIn ($Jpos+2) ($Jpos+6)]"]
        :if ($UTFCode>=0xD800 and $UTFCode<=0xDFFF) do={
        # Surrogate pair
          :set Unicode  (($UTFCode & 0x3FF) << 10)
          :set UTFCode [:tonum "0x$[:pick $JSONIn ($Jpos+8) ($Jpos+12)]"]
          :set Unicode ($Unicode | ($UTFCode & 0x3FF) | 0x10000)
          :set TempString ($TempString . [:pick $JSONIn $StartIdx $Jpos] . [$fUnicodeToUTF8 $Unicode])         
          :set Jpos ($Jpos + 12)
        } else= {
        # Basic Multilingual Plane (BMP)
          :set Unicode $UTFCode
          :set TempString ($TempString . [:pick $JSONIn $StartIdx $Jpos] . [$fUnicodeToUTF8 $Unicode])
          :set Jpos ($Jpos + 6)
        }
        :set StartIdx $Jpos
        :if ($Jdebug) do={:put "fJParseString Unicode: $Unicode"}
      } else={
        :if ($Char2 ~ "[\\bfnrt\"]") do={
          :if ($Jdebug) do={:put "fJParseString escape: Char+Char2 $Char$Char2"}
          :set TempString ($TempString . [:pick $JSONIn $StartIdx $Jpos] . [[:parse "(\"\\$Char2\")"]])
          :set Jpos ($Jpos + 2)
          :set StartIdx $Jpos
        } else={
          :if ($Char2 = "/") do={
            :if ($Jdebug) do={:put "fJParseString /: Char+Char2 $Char$Char2"}
            :set TempString ($TempString . [:pick $JSONIn $StartIdx $Jpos] . "/")
            :set Jpos ($Jpos + 2)
            :set StartIdx $Jpos
          } else={
            :put "Err.Raise 8732. Invalid escape"
            :set Jpos ($Jpos + 2)
          }
        }
      }
    } else={
      :set Jpos ($Jpos + 1)
    }
    :set Char [:pick $JSONIn $Jpos]
  }
  :set TempString ($TempString . [:pick $JSONIn $StartIdx $Jpos])
  :set Jpos ($Jpos + 1)
  :if ($Jdebug) do={:put "fJParseString: $TempString"}
  :return $TempString
}}

#-------------------------------- fJParseNumber ---------------------------------------------------------------
:global fJParseNumber
:if (!any $fJParseNumber) do={ :global fJParseNumber do={
  :global Jpos
  :local StartIdx
  :global JSONIn
  :global Jdebug
  :local NumberString
  :local Number

  :set StartIdx $Jpos   
  :set Jpos ($Jpos + 1)
  :while ($Jpos < [:len $JSONIn] and [:pick $JSONIn $Jpos]~"[eE0-9.+-]") do={
    :set Jpos ($Jpos + 1)
  }
  :set NumberString [:pick $JSONIn $StartIdx $Jpos]
  :set Number [:tonum $NumberString] 
  :if ([:typeof $Number] = "num") do={
    :if ($Jdebug) do={:put "fJParseNumber: StartIdx=$StartIdx Jpos=$Jpos $Number ($[:typeof $Number])"}
    :return $Number
  } else={
    :if ($Jdebug) do={:put "fJParseNumber: StartIdx=$StartIdx Jpos=$Jpos $NumberString ($[:typeof $NumberString])"}
    :return $NumberString
  }
}}

#-------------------------------- fJParseArray ---------------------------------------------------------------
:global fJParseArray
:if (!any $fJParseArray) do={ :global fJParseArray do={
  :global Jpos
  :global JSONIn
  :global Jdebug
  :global fJParse
  :global fJSkipWhitespace
  :local Value
  :local ParseArrayRet [:toarray ""]
  
  $fJSkipWhitespace    
  :while ($Jpos < [:len $JSONIn] and [:pick $JSONIn $Jpos]!= "]") do={
    :set Value [$fJParse true]
    :set ($ParseArrayRet->([:len $ParseArrayRet])) $Value
    :if ($Jdebug) do={:put "fJParseArray: Value="; :put $Value}
    $fJSkipWhitespace
    :if ([:pick $JSONIn $Jpos] = ",") do={
      :set Jpos ($Jpos + 1)
      $fJSkipWhitespace
    }
  }
  :set Jpos ($Jpos + 1)
#  :if ($Jdebug) do={:put "ParseArrayRet: "; :put $ParseArrayRet}
  :return $ParseArrayRet
}}

# -------------------------------- fJParseObject ---------------------------------------------------------------
:global fJParseObject
:if (!any $fJParseObject) do={ :global fJParseObject do={
  :global Jpos
  :global JSONIn
  :global Jdebug
  :global fJSkipWhitespace
  :global fJParseString
  :global fJParse
# Syntax :local ParseObjectRet ({}) don't work in recursive call, use [:toarray ""] for empty array!!!
  :local ParseObjectRet [:toarray ""]
  :local Key
  :local Value
  :local ExitDo false
  
  $fJSkipWhitespace
  :while ($Jpos < [:len $JSONIn] and [:pick $JSONIn $Jpos]!="}" and !$ExitDo) do={
    :if ([:pick $JSONIn $Jpos]!="\"") do={
      :put "Err.Raise 8732. Expecting property name"
      :set ExitDo true
    } else={
      :set Jpos ($Jpos + 1)
      :set Key [$fJParseString]
      $fJSkipWhitespace
      :if ([:pick $JSONIn $Jpos] != ":") do={
        :put "Err.Raise 8732. Expecting : delimiter"
        :set ExitDo true
      } else={
        :set Jpos ($Jpos + 1)
        :set Value [$fJParse true]
        :set ($ParseObjectRet->$Key) $Value
        :if ($Jdebug) do={:put "fJParseObject: Key=$Key Value="; :put $Value}
        $fJSkipWhitespace
        :if ([:pick $JSONIn $Jpos]=",") do={
          :set Jpos ($Jpos + 1)
          $fJSkipWhitespace
        }
      }
    }
  }
  :set Jpos ($Jpos + 1)
#  :if ($Jdebug) do={:put "ParseObjectRet: "; :put $ParseObjectRet}
  :return $ParseObjectRet
}}

# ------------------- fByteToEscapeChar ----------------------
:global fByteToEscapeChar
:if (!any $fByteToEscapeChar) do={ :global fByteToEscapeChar do={
#  :set $1 [:tonum $1]
  :return [[:parse "(\"\\$[:pick "0123456789ABCDEF" (($1 >> 4) & 0xF)]$[:pick "0123456789ABCDEF" ($1 & 0xF)]\")"]]
}}

# ------------------- fUnicodeToUTF8----------------------
:global fUnicodeToUTF8
:if (!any $fUnicodeToUTF8) do={ :global fUnicodeToUTF8 do={
  :global fByteToEscapeChar
#  :local Ubytes [:tonum $1]
  :local Nbyte
  :local EscapeStr ""

  :if ($1 < 0x80) do={
    :set EscapeStr [$fByteToEscapeChar $1]
  } else={
    :if ($1 < 0x800) do={
      :set Nbyte 2
    } else={  
      :if ($1 < 0x10000) do={
        :set Nbyte 3
      } else={
        :if ($1 < 0x20000) do={
          :set Nbyte 4
        } else={
          :if ($1 < 0x4000000) do={
            :set Nbyte 5
          } else={
            :if ($1 < 0x80000000) do={
              :set Nbyte 6
            }
          }
        }
      }
    }
    :for i from=2 to=$Nbyte do={
      :set EscapeStr ([$fByteToEscapeChar ($1 & 0x3F | 0x80)] . $EscapeStr)
      :set $1 ($1 >> 6)
    }
    :set EscapeStr ([$fByteToEscapeChar (((0xFF00 >> $Nbyte) & 0xFF) | $1)] . $EscapeStr)
  }
  :return $EscapeStr
}}

# ------------------- Load JSON from arg --------------------------------
global JSONLoads
if (!any $JSONLoads) do={ global JSONLoads do={
    global JSONIn $1
    global fJParse
    local ret [$fJParse]
    set JSONIn
    global Jpos; set Jpos
    global Jdebug; if (!$Jdebug) do={set Jdebug}
    return $ret
}}

# ------------------- Load JSON from file --------------------------------
global JSONLoad
if (!any $JSONLoad) do={ global JSONLoad do={
    if ([len [/file find name=$1]] > 0) do={
        global JSONLoads
        return [$JSONLoads [/file get $1 contents]]
    }
}}

# ------------------- Unload JSON parser library ----------------------
global JSONUnload
if (!any $JSONUnload) do={ global JSONUnload do={
    global JSONIn; set JSONIn
    global Jpos; set Jpos
    global Jdebug; set Jdebug
    global fByteToEscapeChar; set fByteToEscapeChar
    global fJParse; set fJParse
    global fJParseArray; set fJParseArray
    global fJParseNumber; set fJParseNumber
    global fJParseObject; set fJParseObject
    global fJParsePrint; set fJParsePrint
    global fJParsePrintVar; set fJParsePrintVar
    global fJParseString; set fJParseString
    global fJSkipWhitespace; set fJSkipWhitespace
    global fUnicodeToUTF8; set fUnicodeToUTF8
    global JSONLoads; set JSONLoads
    global JSONLoad; set JSONLoad
    global JSONUnload; set JSONUnload
}}
}
# ------------------- End JParseFunctions----------------------
# ===========================    json parse related end  ========================================


:local makaput do={
    # :$makaput ("resolver failed") $CFDebug
    if ($2 = true) do={
        :put "CF:$1"
        :log info ("CF:$1")
    }
}

:local b 0
:foreach ENTRY in=([/system script job find script="$scirptName"]) do={:set b ($b + 1)}
:if ($b > 3) do={/system script job remove [find script="$scirptName"]}

if ($b > 1) do={
  $makaput "alreay running...." $CFDebug
  /tool fetch url="http://127.0.0.1:64455" http-method=get mode=http
}

# function for geting pulic ipv4 address
:local getPublicIPv4 do={
    # $getPublicIPv4 "ipv4interfacename"
    :local retIP
    :set retIP [/ip address get [/ip address find interface=$1 ] address];
    :set retIP [:pick $retIP 0 [:find $retIP "/"]];
    :return $retIP
}

#function for geting pulic ipv6 address
:local getPublicIPv6v1 do={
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


:local CFAPI do={
    # $CFAPI method="get" mode="https" url="" email="" token="" data=""
    :global JSONLoads
    :local retValue false
    :local continue true
    :for i from=1 to=3 step=1 do={
        :if (continue = true) do={
            :do {
                if ($CFDebug = true) do={:put ("$i/3 tring $url .......")}
                :set retValue ([/tool fetch http-method=$method mode=$mode url=$url http-header-field="X-Auth-Email:$email,X-Auth-Key:$token,content-type:application/json" http-data="$data" output=user as-value]->"data")
                :set continue false
            } on-error={
                :delay 1s;
            }
        }
    }
    :if (retValue != false) do={ :set retValue [$JSONLoads $retValue] } else={ $makaput ("all try are failed!") $CFDebug;}   
    :return $retValue
}

:global CFDNSRECORDS
:local pullDNSRecord false

# 检查全局变量中是否存在CFDNSRECORDS
:if (!any $CFDNSRECORDS or $CFDNSRECORDS = false) do={
    :set pullDNSRecord true
}
:if ( $pullDNSRecord = true) do={
    $makaput ("updating CFDNSRECORDS .....") $CFDebug
    :local CFdnsrecordsurl "https://api.cloudflare.com/client/v4/zones/$CFzoneid/dns_records"
    :set CFDNSRECORDS [$CFAPI method="get" mode="https" url=$CFdnsrecordsurl email=$CFemail token=$CFtkn CFDebug=$CFDebug]
    # break this sctipt and wait for next run;
    # $makaput "please run it again" $CFDebug
    # /tool fetch url="http://127.0.0.1:64455" http-method=get mode=http
}

:local CFDNSONLINEV4 false
:local CFDNSONLINEV46 false
:local CFDNSONLINEV6 false

# find domain id
:if ($CFDNSRECORDS != false) do={
    :foreach ele in=($CFDNSRECORDS->"result") do={
        :if ($ele->"name" = $CFdomain and $ele->"type" = "A") do={
            :set CFdomainid ($ele->"id")
            :set CFDNSONLINEV4 ($ele->"content")

        }
        :if ($ele->"name" = $CFdomain and $ele->"type" = "AAAA") do={
            :set CFdomainid46 ($ele->"id")
            :set CFDNSONLINEV46 ($ele->"content")
        }
        :if ($ele->"name" = $CFdomain6 and $ele->"type" = "AAAA") do={
            :set CFdomainid6 ($ele->"id")
            :set CFDNSONLINEV6 ($ele->"content")
        }
    }
}

# get public address
:local WANip  [$getPublicIPv4 $WANInterface4]
:local WANip6 [$getPublicIPv6 $WANInterface6]

# define default value
:local justcreatedns4 false
:local justcreatedns46 false
:local justcreatedns6 false

# =========== check dns records and creat it ===========================
:local updateDNSURL "https://api.cloudflare.com/client/v4/zones/$CFzoneid/dns_records"
:if ($CFdomainid = false) do={
    # reset CFDNSRECORDS
    :set CFDNSRECORDS false
    $makaput ("creating $CFdomain=$WANip dns record") $CFDebug
    :local data "{\"content\":\"$WANip\",\"name\":\"$CFdomain\",\"type\":\"A\",\"proxied\":false,\"ttl\":$CFttl}"
    :local resp [$CFAPI method="post" mode="https" url=$updateDNSURL email=$CFemail token=$CFtkn data=$data CFDebug=$CFDebug]
    :if ($resp != false and $resp->"success" = true) do={
        $makaput ("create dns $CFdomain=$WANip success!") $CFDebug
        :set justcreatedns4 true
        :set CFdomainid ($resp->"result"->"id")
    } else={
        $makaput ("create dns $CFdomain=$WANip failed!") $CFDebug
    }
}

:if ($CFdomainid46 = false) do={
    # reset CFDNSRECORDS
    :set CFDNSRECORDS false
    $makaput ("creating $CFdomain=$WANip6 dns record") $CFDebug
    :local data "{\"content\":\"$WANip6\",\"name\":\"$CFdomain\",\"type\":\"AAAA\",\"proxied\":false,\"ttl\":$CFttl}"
    :local resp [$CFAPI method="post" mode="https" url=$updateDNSURL email=$CFemail token=$CFtkn data=$data CFDebug=$CFDebug]
    :if ($resp != false and $resp->"success" = true) do={
        $makaput ("create dns $CFdomain=$WANip success!") $CFDebug
        :set justcreatedns46 true
        :set CFdomainid46 ($resp->"result"->"id")
    } else={
        $makaput ("create dns $CFdomain=$WANip6 failed!") $CFDebug
    }
}

:if ($CFdomainid6 = false) do={
    :set CFDNSRECORDS false
    $makaput ("creating $CFdomain6=$WANip6 dns record") $CFDebug
    :local data "{\"content\":\"$WANip6\",\"name\":\"$CFdomain6\",\"type\":\"AAAA\",\"proxied\":false,\"ttl\":$CFttl}"
    $makaput $data $CFDebug
    :local resp [$CFAPI method="post" mode="https" url=$updateDNSURL email=$CFemail token=$CFtkn data=$data CFDebug=$CFDebug]
    :if ($resp != false and $resp->"success" = true) do={
        $makaput ("create dns $CFdomain6=$WANip6 success!") $CFDebug
        :set justcreatedns6 true
        :set CFdomainid6 ($resp->"result"->"id")
    } else={
        $makaput ("create dns $CFdomain6=$WANip6 failed!") $CFDebug
    }
}


# =========== check dns records and creat it end ===========================
:if ( $justcreatedns4 = true or $justcreatedns46 = true or $justcreatedns6 = true) do={
    :set CFDNSRECORDS false
    # break this sctipt and run again for getting and resolving correct domainid from CF's API;
    $makaput "please run it again" $CFDebug
    /tool fetch url="http://127.0.0.1:64455" http-method=get mode=http
}


# do { 
#     :set resolvedIP [:resolve $CFdomain]; 
# } on-error={
#     $makaput ("resove $CFdomain  failed") $CFDebug;
#     :set resolvedIP false;
# }
# do { 
#     :set resolvedIP6 [:resolve $CFdomain6]; 
# } on-error={
#     $makaput ("resove $CFdomain6 failed") $CFDebug;
#     :set resolvedIP6 false;
# }

# $makaput ("WANip=$WANip resolvedIP=$resolvedIP") $CFDebug
# $makaput ("WANip6=$WANip6 resolvedIP6=$resolvedIP6") $CFDebug



# update ipv4 dns record
:if ($CFDNSONLINEV4 != $WANip and $justcreatedns4 = false and $CFdomainid != false) do={
    $makaput ("updateing dns $CFdomain=$WANip") $CFDebug
    :set CFDNSRECORDS false

    :local url "https://api.cloudflare.com/client/v4/zones/$CFzoneid/dns_records/$CFdomainid"
    :local data "{\"type\":\"A\",\"name\":\"$CFdomain\",\"content\":\"$WANip\",\"ttl\":$CFttl,\"proxied\":false}"
    $makaput $data $CFDebug
    :local resp [$CFAPI method="put" mode="https" url=$url email=$CFemail token=$CFtkn data=$data CFDebug=$CFDebug]
    $makaput $resp $CFDebug
    :if ($resp != false and $resp->"success" = true) do={
        $makaput ("updateing dns $CFdomain=$WANip success!") $CFDebug
    } else={
        $makaput ("updateing dns $CFdomain=$WANip failed!") $CFDebug
    }
    # /ip dns cache flush
} else={
    $makaput ("$CFdomain=$WANip has no change") $CFDebug
}

:if ($WANip6 = false) do={
    $makaput ("no ipv6") $CFDebug
}

:if ($CFDNSONLINEV6 != $WANip6) do={
    :set CFDNSRECORDS false

    # update ipv46 dns record
    :if ($justcreatedns46 = false and $CFdomainid46 != false and $CFDNSONLINEV46 != $WANip6) do={
        #双栈
        :local url "https://api.cloudflare.com/client/v4/zones/$CFzoneid/dns_records/$CFdomainid46"
        :local data "{\"type\":\"AAAA\",\"name\":\"$CFdomain\",\"content\":\"$WANip6\",\"ttl\":$CFttl,\"proxied\":false}"
        $makaput $data $CFDebug
        :local resp [$CFAPI method="put" mode="https" url=$url email=$CFemail token=$CFtkn data=$data CFDebug=$CFDebug]
        :if ($resp != false and $resp->"success" = true) do={
            $makaput ("updateing dns $CFdomain=$WANip6 success!") $CFDebug
        } else={
            $makaput ("updateing dns $CFdomain=$WANip6 failed!") $CFDebug;
        }
        # /ip dns cache flush
    } else={
        $makaput ("$CFdomain=$WANip6 has no change") $CFDebug
    }

    # update ipv6 dns record
    :if ($justcreatedns6 = false and $CFdomainid6 != false and $CFDNSONLINEV6 != $WANip6 ) do={
        
        :local url "https://api.cloudflare.com/client/v4/zones/$CFzoneid/dns_records/$CFdomainid6"
        :local data "{\"type\":\"AAAA\",\"name\":\"$CFdomain6\",\"content\":\"$WANip6\",\"ttl\":$CFttl,\"proxied\":false}"
        $makaput $data $CFDebug
        :local resp [$CFAPI method="put" mode="https" url=$url email=$CFemail token=$CFtkn data=$data CFDebug=$CFDebug]
        :if ($resp != false and $resp->"success" = true) do={
            $makaput ("updateing dns $CFdomain6=$WANip6 success!") $CFDebug
        } else={
            $makaput ("updateing dns $CFdomain6=$WANip6 failed!") $CFDebug;
        }
        # /ip dns cache flush
    } else={
        $makaput ("$CFdomain6=$WANip6 has no change or CFdomainid6=$CFdomainid6") $CFDebug
    }

} else={
    $makaput ("ipv6 has not changed") $CFDebug
}
