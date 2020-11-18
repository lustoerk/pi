# Raspi Setup Steps


## Preparation
* Buy Pi
* prepare SD Card
* enable SSH by creating "ssh" file in root


## Configuration
* change PW
* setup [static IP](https://www.elektronik-kompendium.de/sites/raspberry-pi/1912151.htm)
	* sudo vi /etc/dhcpcd.conf
	* edit `interface eth0` accordingly
* sudo apt-get update -y && sudo apt-get upgrade -y
* sudo apt-get install wget bash-utils bash-completion vim git speedtest-cli tmux
* sudo raspi-config
	* change to "boot into cli"

### [24/7 Configuration](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002251.htm)
[] USB Sticks & Backups
[x] reduce [Memory Split to 16 MB](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002121.htm)
[] [disable swapping](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002131.htm)
[] [restrict root](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002231.htm)
[x] [reduce size of image](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002111.htm)

### setup [log2ram](https://github.com/azlux/log2ram)
`curl -Lo log2ram.tar.gz https://github.com/azlux/log2ram/archive/master.tar.gz
tar xf log2ram.tar.gz
cd log2ram-master
chmod +x install.sh && sudo ./install.sh
cd ..
rm -r log2ram-master`


## [Security settings](https://github.com/imthenachoman/How-To-Secure-A-Linux-Server) or [Elektronik Kompendiums Guide](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002251.htm) or [Thomas Krenn](https://www.thomas-krenn.com/de/wiki/Absicherung_eines_Debian_Servers)
1. SSH
  1.1 use Keys
  1.2 allowGroup
  1.3 Change Port to 22722
2. [Automatic Upgrades](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002101.htm)
3. 

### [fail2ban](http://kamilslab.com/2016/12/11/how-to-install-fail2ban-on-the-raspberry-pi/)



# PiHole Setup

### [Hostnames](https://discourse.pi-hole.net/t/howto-using-pi-hole-as-lan-dns-server/533)
### [PiHole+Unbound](https://medium.com/@puhuresi/how-to-install-pi-hole-and-unbound-a-beginners-guide-285456141ed3)
### [Extend Blocklists](https://www.reddit.com/r/oisd_blocklist/comments/dwxgld/dbloisdnl_internets_1_domain_blocklist/)
### Enable IPv6
* [1st source](https://unix.stackexchange.com/questions/449412/how-to-get-pi-hole-to-work-with-ipv6)
* [2nd](https://adminforge.de/dns/pi-hole-ipv6-und-die-fritzbox/)
### [Enable DHCP](https://discourse.pi-hole.net/t/how-do-i-use-pi-holes-built-in-dhcp-server-and-why-would-i-want-to/3026)
### [Setup local domain](http://blog.centurio.net/2018/10/28/howto-setup-local-dns-domains-and-adresses-in-pihole/)
* [other strategy](https://www.howtogeek.com/167190/how-and-why-to-assign-the-.local-domain-to-your-raspberry-pi/)
### [WPAD Catching](https://www.mielke.de/blog/Was-man-mit-dem-Pi-hole-noch-so-machen-kann--494/)



# [Wireguard Setup](https://github.com/adrianmihalko/raspberrypiwireguard/blob/master/README.md)

## Server side
* Install, enable forwarding, setup iptables
* wg genkey, wg pubkey
  * wg genkey | tee server\_privatekey | wg pubkey > server\_publickey
* /etc/wireguard/wg0.conf

```
[Interface]
Address = 192.168.99.1/24
ListenPort = 51820
DNS = 192.168.1.5
PrivateKey = 4FJKvmQNFV1zLvgEAy5r5XNiKhoE++9flJRXDCYGz18=

PostUp = iptables -A FORWARD -i %i -j ACCEPT; iptables -A FORWARD -o %i -j ACCEPT; iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -j ACCEPT; iptables -D FORWARD -o %i -j ACCEPT; iptables -t nat -D POSTROUTING -o eth0 -j MASQUERADE

[Peer]
/# Client1 - Smartphone
PublicKey = ULtGEIkmSFOBC1FCs7BJ/Ffa6V1ea229p6SVK733bxk=
AllowedIPs = 192.168.99.2/32
PersistentKeepalive = 60

[Peer]
/# Client2 - NextCloud
PublicKey = xf7+NxP2J2hYPHVrd33bH6mVdmSf1naHdj6fxGhUAAs=
AllowedIPs = 192.168.99.3/32
PersistentKeepalive = 60
```

* wg-quick up /etc/wireguard/wg0.conf

## Client side (e.g. NC)
* Install
* on Server: wg genkey | tee peer1\_privatekey | wg pubkey > peer1\_publickey
* /etc/wireguard/wg0.conf

```
[Interface]
Address = 192.168.99.3/24
PrivateKey = cP4lnTtKU+oH0M/+41eCDxny3qL96r07f630erbE4kg=

[Peer]
Endpoint = kuh.duckdns.org:51820
PublicKey = kSSzr4V6WzkXoMzaatdMKYSDMkfoFzCTdzAIMdkqyhs=
AllowedIPs = 192.168.99.0/24, 192.168.1.0/24
PersistentKeepalive = 60
```


# Network Setup
* [PiHole & Fritzbox](https://discourse.pi-hole.net/t/pi-hole-und-fritzbox-setup-anleitung/7313)
	* 


# Maintenance


## Updating
https://github.com/pi-hole/docker-pi-hole#upgrading-persistence-and-customizations


## Troubleshooting
* Test with www.doubleclick.net
* verify dns server are set


## Problem
* Ads get trough by using the local domain: livechatinc.com goes livechatinc.com.fritz.box
* No clue how to update the container
* All Queries are PTRs and come from Meraki
* PiHole should have localhost in /etc/resolv.conf (?)


## [NXDOMAIN & Null Blocking with FTLDNS](https://pi-hole.net/2018/05/18/nxdomain-and-null-blocking-with-ftldns/)
* No Such Domain

## Specific Settings
* 


# More Sources:
* [Wireguard on the Go](https://www.reddit.com/r/pihole/comments/bl4ka8/guide_pihole_on_the_go_with_wireguard/)
* [Wireguard with PiHole DNS](https://www.reddit.com/r/pihole/comments/bnihyz/guide_how_to_install_wireguard_on_a_raspberry_pi/)
* [wireguard](https://github.com/pirate/wireguard-docs)
* [PiHole Installation from Scratch](https://www.myhelpfulguides.com/2018/07/15/install-pi-hole-raspbian-lite/)



# Todo
* DHCP Fallback
* Automatic Updating
* Setup Unbound in Docker/Portainer
* 
