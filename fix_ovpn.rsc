
:local domain "dabaov6.makaflow.com"
:local ovpnname "ovpn-out1"

:local serveripv6 [:resolve $domain server=119.29.29.29]
:local recordip [interface/ovpn-client/get $ovpnname connect-to]

:if ($serveripv6!=$recordip) do={
    interface/ovpn-client/set $ovpnname connect-to=$serveripv6
    :log info ("ovpn-ipv6 CHANGE [".$domain."] CHANGE FORM [".$recordip."] TO [".$serveripv6."]")
}