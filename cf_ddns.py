
import subprocess
import json
import requests
import time
import os
import pickle
from datetime import datetime
import pathlib 
import argparse
datetime.now().hour
CFDebug = True


config1 = {
    "routeros_addr":"http://192.168.32.1",
    "routeros_user":"makaflow",
    "routeros_passwd":"Txzmm23!",
    "proxy": {"http":"http://Clash:TdocGZjr@192.168.48.2:7890", "https":"http://Clash:TdocGZjr@192.168.48.2:7890"},
    "WANInterface4":"pppoe-wan",
    "WANInterface6":"pppoe-wan",
    "CFdomain": "dabao.makaflow.com",
    "CFdomain6": "dabaov6.makaflow.com",
    "CFemail":"makaspacex@outlook.com",
    "CFtkn":"65669446c02fcf38ae25d291b34ba509e31f8",
    "CFzoneid":"50e1b854041d9060e8179b6dfce96c0e",
    "CFttl": 60
}

config2= {
    "routeros_addr":"http://192.168.6.1",
    "routeros_user":"makaflow",
    "routeros_passwd":"Txzmm23!",
    "proxy": {"http":"http://Clash:Ap60nssi@192.168.40.2:7890", "https":"http://Clash:Ap60nssi@192.168.40.2:7890"},
    "WANInterface4":"wan",
    "WANInterface6":"wan",
    "CFdomain": "xiaohei.makaflow.com",
    "CFdomain6": "xiaoheiv6.makaflow.com",
    "CFemail":"makaspacex@outlook.com",
    "CFtkn":"65669446c02fcf38ae25d291b34ba509e31f8",
    "CFzoneid":"50e1b854041d9060e8179b6dfce96c0e",
    "CFttl": 60
}

configs = {"default": config1,  "dabao":config1,"xiaohei":config2}


# ======================================================================================

def getFTime():
    return datetime.now().strftime('%Y/%m/%d %H:%M:%S')


def display_msg(content, level="INFO"):
    p = True
    if level == "DEBUG":
        p = CFDebug
    elif level == "INFO":
        p = True
    if p:
        print(f"{getFTime()} {level:5} {content}")


class CFDDNSROSClient(object):

    # ipv4 domainid
    CFdomainid =  False
    # ipv46 domainid
    CFdomainid46 = False
    # ipv6 domainid
    CFdomainid6 = False

    # ipv4
    WANip = False
    # ipv6
    WANip6 = False
    
    CFDNSRECORDS = False
    

    CFDNSONLINEV4 = False
    CFDNSONLINEV46 = False
    CFDNSONLINEV6 = False

    def __init__(self, config) -> None:
        self.config = config
        self.routeros_addr = config['routeros_addr']
        self.routeros_user = config['routeros_user']
        self.routeros_passwd = config['routeros_passwd']
        self.proxy = config['proxy']
        self.WANInterface4 = config['WANInterface4']
        self.WANInterface6 = config['WANInterface6']
        self.CFdomain = config['CFdomain']
        self.CFdomain6 = config['CFdomain6']
        self.CFemail = config['CFemail']
        self.CFtkn = config['CFtkn']
        self.CFzoneid = config['CFzoneid']
        self.CFttl = config['CFttl']

        self.setup()
        
    def setup(self):
        cf_session = requests.Session()
        cf_session.proxies =  self.proxy
        self.cf_session_headers = {
                "Content-Type": "application/json",
                "X-Auth-Email": f"{ self.CFemail}",
                "X-Auth-Key": f"{ self.CFtkn}"
            }
        cf_session.headers = self.cf_session_headers
        self.cf_session = cf_session

    def ros_get(self, cmd):
        
        auth_p = f"-k -u {self.routeros_user}:{self.routeros_passwd}"
        url = f"{self.routeros_addr}/rest{cmd}"
        req_url = f'curl {auth_p} --silent --connect-timeout 1 "{url}"'
        f = subprocess.Popen(req_url, shell=True, stdout=subprocess.PIPE)
        res = f.stdout.readlines()
        resp_text = b"".join(res).decode("utf-8")
        ret  = json.loads(resp_text)
        
        return ret

    def getIPv4(self):
        ret_ip = False
        try:
            r = self.ros_get(f"/ip/address?interface={self.WANInterface4}")
            if len(r) == 0:
                raise Exception("no result")
            ret_ip = r[0]['address']
            ret_ip = ret_ip.split("/")[0]
        except:
            ret_ip = False
        return ret_ip


    def getIPv6(self):
        ret_ip = False
        try:
            status = self.ros_get(f"/ipv6/dhcp-client?interface={self.WANInterface6}")[0]['status']
            if status != "bound":
                raise Exception("not found bound ip")
            dhcp_client = self.ros_get(f"/ipv6/dhcp-client?interface={self.WANInterface6}&status=bound")[0]
            
            if "address" in dhcp_client.keys():
                ret_ip = dhcp_client['address'].split(", ")[0]
            else:
                address = self.ros_get(f"/ipv6/address?interface={self.WANInterface6}")[0]['address']
                ret_ip = address.split("/")[0]
        except:
            ret_ip = False
        return ret_ip

        

    def CFAPI(self, url, method="GET", maxtry=3, **kwargs)-> dict:
        ret = {"success":True, "result":{}}
        
        for _ in range(maxtry):
            try:
                kwargs.setdefault("allow_redirects", True)
                resp = self.cf_session.request(method=method, url=url, headers=self.cf_session_headers, **kwargs)
                if resp.status_code != 200:
                    if str(resp.status_code).startswith('4'):
                        ret= json.loads(resp.text)
                        break
                    else:
                        raise Exception(resp.text)
                ret= json.loads(resp.text)
                break
            
            except Exception as e:
                ret['success'] = False
                display_msg(e)
                time.sleep(1)
        return ret


    def update_cf_records(self, force_online=False):
        
        pull = False
        if force_online:
            pull = True
        elif not os.path.exists(self.cf_record_path):
            pull = True
        else:
            pull = False
            display_msg(f"loading CFDNSRECORDS from {self.cf_record_path}", level="DEBUG")
            self.CFDNSRECORDS = pickle.load(open(self.cf_record_path,'rb'))
            if self.CFDNSRECORDS is False:
                pull = True
        if pull:
            display_msg(f"loading CFDNSRECORDS online", level="DEBUG")
            self.CFDNSRECORDS = self.CFAPI(url=f"https://api.cloudflare.com/client/v4/zones/{self.CFzoneid}/dns_records")
            pickle.dump(self.CFDNSRECORDS, open(self.cf_record_path,'wb+'))
        return self.CFDNSRECORDS


    def reset_cf_records(self):
        global CFDNSRECORDS
        CFDNSRECORDS = False
        # Python 3.8+
        pathlib.Path(self.cf_record_path).unlink(missing_ok=True)

    def find_dns_id(self):
        
        self.CFdomainid, self.CFdomainid46, self.CFdomainid6 = False, False, False
        
        if self.CFDNSRECORDS is  False:
            return False
        
        
        _rr = self.CFDNSRECORDS.get("result", [])
        
        for ele in _rr:
            if ele['name'] == self.CFdomain and ele['type'] == "A":
                self.CFdomainid = ele['id']
                self.CFDNSONLINEV4 = ele['content']
            elif ele['name'] == self.CFdomain and ele['type'] == "AAAA":
                self.CFdomainid46 = ele['id']
                self.CFDNSONLINEV46 = ele['content']
            elif ele['name'] == self.CFdomain6 and ele['type'] == "AAAA":
                self.CFdomainid6 = ele['id']
                self.CFDNSONLINEV6 = ele['content']
        
        if self.CFdomainid and self.CFdomainid46 and self.CFdomainid6:
            return True
        
        return False

    def check_dns_records(self):
        cc = False
        
        updateDNSURL  = f"https://api.cloudflare.com/client/v4/zones/{self.CFzoneid}/dns_records"
        if self.CFdomainid is False:
            display_msg(f"creating dns records {self.CFdomain}={self.WANip} ", level="DEBUG")
            data = {"content":self.WANip, "name":self.CFdomain, "type":"A", "proxied":False, "ttl":self.CFttl}
            resp = self.CFAPI(url=updateDNSURL, method="POST", json=data)
            cc = True
            if resp['success']:
                display_msg(f"success", level="DEBUG")
                self.CFdomainid = resp['result']['id']
                self.CFDNSONLINEV4 = data['content']
            else:
                display_msg(f"failed", level="DEBUG")
            
                                    
        if self.WANip6 and self.CFdomainid46 is False :
            display_msg(f"creating dns records {self.CFdomain}={self.WANip6} ", level="DEBUG")
            data = {"content":self.WANip6, "name":self.CFdomain, "type":"AAAA", "proxied":False, "ttl":self.CFttl}
            resp = self.CFAPI(url=updateDNSURL, method="POST", json=data)
            
            if resp['success']:
                display_msg(f"success", level="DEBUG")
                self.CFdomainid46 = resp['result']['id']
                self.CFDNSONLINEV46 = data['content']
            else:
                display_msg(f"failed", level="DEBUG")
            

        if self.WANip6 and self.CFdomainid6 is False:
            display_msg(f"creating dns records {self.CFdomain6}={self.WANip6} ", level="DEBUG")
            data = {"content":self.WANip6, "name":self.CFdomain6, "type":"AAAA", "proxied":False, "ttl":self.CFttl}
            resp = self.CFAPI(url=updateDNSURL, method="POST", json=data)
            if resp['success']:
                display_msg(f"success", level="DEBUG")
                self.CFdomainid6 = resp['result']['id']
                self.CFDNSONLINEV6 = data['content']
            else:
                display_msg(f"failed", level="DEBUG")
            
        if cc:
            self.reset_cf_records()
            self.update_cf_records(force_online=True)
            self.find_dns_id()
    
    def run(self):

        display_msg(f"{self.WANInterface4} IP: {self.getIPv4()}")
        display_msg(f"{self.WANInterface6} IPv6: {self.getIPv6()}")
        self.cf_record_path = f"/tmp/dns_{self.CFdomain}"
        
        ret = False
        self.update_cf_records(force_online=False)
        for _ in range(3):
            ret = self.find_dns_id()
            if ret is False:
                self.update_cf_records(force_online=True)
            else:
                break
        
        if ret is False:
            display_msg(f"dns_id not found! process will exist.")
            return False
        
        # get public address
        self.WANip = self.getIPv4()
        self.WANip6 = self.getIPv6()

        self.check_dns_records()

        display_msg(f"online_dns { self.CFdomain} v4:{ self.CFDNSONLINEV4} v6:{self.CFDNSONLINEV46}")
        display_msg(f"online_dns { self.CFdomain6} v6:{ self.CFDNSONLINEV6}")

        dns_base_url = f"https://api.cloudflare.com/client/v4/zones/{self.CFzoneid}/dns_records"

        updated_dns = False
        
        if self.WANip != self.CFDNSONLINEV4:
            url = f"{dns_base_url}/{self.CFdomainid}"
            payload = {"content":self.WANip, "name":self.CFdomain, "type":"A", "proxied": False, "ttl":self.CFttl}
            resp = self.CFAPI(url=url, method="PUT", json=payload)
            if resp['success']:
                updated_dns = True
                display_msg(f"update dns {self.CFdomain}={self.WANip} success!")
            else:
                display_msg(f"update dns {self.CFdomain}={self.WANip} failed! {resp}")
        else:
            display_msg(f"{self.CFdomain}={self.WANip} is not changing")


        if self.WANip6:
            if self.WANip6 != self.CFDNSONLINEV46:
                url = f"{dns_base_url}/{self.CFdomainid46}"
                data = {"content":self.WANip6, "name":self.CFdomain, "type":"AAAA", "proxied":False, "ttl":self.CFttl}
                resp = self.CFAPI(url=url, method="PUT", json=data)
                if resp['success']:
                    updated_dns = True
                    display_msg(f"update dns {self.CFdomain}={self.WANip6} success!")
                else:
                    display_msg(f"update dns {self.CFdomain}={self.WANip6} failed! {resp}")
            else:
                display_msg(f"{self.CFdomain} {self.CFDNSONLINEV46}={self.WANip6} is not changing")
            
            if self.WANip6 != self.CFDNSONLINEV6:
                url = f"{dns_base_url}/{self.CFdomainid6}"
                data = {"content":self.WANip6, "name":self.CFdomain6, "type":"AAAA", "proxied":False, "ttl":self.CFttl}
                resp = self.CFAPI(url=url, method="PUT", json=data)
                if resp['success']:
                    updated_dns = True
                    display_msg(f"update dns {self.CFdomain6}={self.WANip6} success!")
                else:
                    display_msg(f"update dns {self.CFdomain6}={self.WANip6} failed! {resp}")
            else:
                display_msg(f"{self.CFdomain6} {self.CFDNSONLINEV6}={self.WANip6} is not changing")
        else:
            display_msg(f"no ipv6 found")
        
        if updated_dns:
            display_msg(f"delting dns records catch:{self.cf_record_path}")
            self.reset_cf_records()

def main():
    parser = argparse.ArgumentParser(description='Update cloudflare dns records. only support for python3.9+. dependency curl')
    
    parser.add_argument('--config', type=str, required=False, default="default", help="config name")
    args = parser.parse_args()

    config_name = args.config
    conf = configs.get(config_name, configs['default'])

    client = CFDDNSROSClient(config=conf)
    client.run()

if __name__ == "__main__":
    main()