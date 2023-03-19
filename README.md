# Raspi Setup Steps
## [Preparation]
* Buy Pi, Case, HDMI- & Power Cable
* [prepare SD Card](https://www.myhelpfulguides.com/2018/07/15/install-pi-hole-raspbian-lite/)
* connect keyboard, display & power

## Configuration 1
* [Basic Server Configuration](https://www.elektronik-kompendium.de/sites/raspberry-pi/2007031.htm)
	* sudo raspi-config: pw, hostname, wifi, keyboard, language, [memory split](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002121.htm), expand filesystem
* setup [static IP](https://www.elektronik-kompendium.de/sites/raspberry-pi/1912151.htm)
	* sudo vi /etc/dhcpcd.conf
	* edit `interface eth0` accordingly
	* shutdown, move to ethernet cable and start
	
## Configuration 2
* [disable swapping](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002131.htm)
* [setup user](https://www.elektronik-kompendium.de/sites/raspberry-pi/2007031.htm)
* [restrict root & pi](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002231.htm)
* sudo apt-get update -y && sudo apt-get upgrade -y && sudo pat-get dist-upgrade -y
* [shrink os](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002111.htm) 
* [Auto-update](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002101.htm)
* sudo apt-get install bash-completion vim git speedtest-cli tmux

### setup [log2ram](https://github.com/azlux/log2ram)
`curl -Lo log2ram.tar.gz https://github.com/azlux/log2ram/archive/master.tar.gz  
tar xf log2ram.tar.gz  
cd log2ram-master  
chmod +x install.sh && sudo ./install.sh  
cd ..  
rm -r log2ram-master`  

## Security Settings
* Install UFW and configure [accordingly](https://www.reddit.com/r/pihole/comments/bl4ka8/guide_pihole_on_the_go_with_wireguard/)
	* apt install ufw
	* sudo ufw allow 22
	* sudo ufw allow from 192.168.1.0/24
	* sudo ufw allow from 192.168.99.0/24
	* sudo ufw deny 80/any
	* sudo ufw deny 53/any
	* sudo ufw enable	

* [Securing SSH](https://www.elektronik-kompendium.de/sites/raspberry-pi/2006101.htm)
	* PermitRootLogin no, AllowGropus ssh  
* [Fine Tuning](https://github.com/imthenachoman/How-To-Secure-A-Linux-Server)
	* [fail2ban](http://kamilslab.com/2016/12/11/how-to-install-fail2ban-on-the-raspberry-pi/)
	* [PSAD](https://gist.github.com/netson/c45b2dc4e835761fbccc)
	
# [Wireguard Setup](https://github.com/adrianmihalko/raspberrypiwireguard/blob/master/README.md)
## Server side
* Install, enable forwarding, setup iptables
* wg genkey, wg pubkey
  * wg genkey | tee server_privatekey | wg pubkey > server_publickey
* sudo vim /etc/wireguard/wg0.conf
`
[Interface]
Address = 192.168.99.1/24
ListenPort = 51820
DNS = 192.168.1.5
PrivateKey = ...
PostUp = iptables -A FORWARD -i %i -j ACCEPT; iptables -A FORWARD -o %i -j ACCEPT; iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -j ACCEPT; iptables -D FORWARD -o %i -j ACCEPT; iptables -t nat -D POSTROUTING -o eth0 -j MASQUERADE

[Peer]
/# Client1 - Smartphone
PublicKey = ...
AllowedIPs = 192.168.99.2/32
PersistentKeepalive = 60

[Peer]
/# Client2 - NextCloud
PublicKey = ...
AllowedIPs = 192.168.99.3/32
PersistentKeepalive = 60
`
* sudo wg-quick up wg0

## Client side (e.g. NC)
* Install
* on Server: wg genkey | tee peer1_privatekey | wg pubkey > peer1_publickey
* sudo vim /etc/wireguard/wg0.conf
`
[Interface]
Address = 192.168.99.3/24
PrivateKey = ...

[Peer]
Endpoint = kuh.duckdns.org:51820
PublicKey = ...
AllowedIPs = 192.168.99.0/24, 192.168.1.0/24
PersistentKeepalive = 60
`

## Last Steps
`systemctl enable wg-quick@wg0
chown -R root:root /etc/wireguard/
chmod -R og-rwx /etc/wireguard/*`


# PiHole
## Setup w. Docker, Portainer and Unbound
* Install Portainer, pull Pihole image and run in [Docker](https://homenetworkguy.com/how-to/install-pihole-on-raspberry-pi-with-docker-and-portainer/)
* Install [Unbound in Docker](https://jsparkes.com/Homelab-Part-1-PiHole/)

## Miscellaneous
* [Extend Blocklists](https://www.reddit.com/r/pihole/comments/dwgb4p/introducing_the/)
* [Setup local domain](http://blog.centurio.net/2018/10/28/howto-setup-local-dns-domains-and-adresses-in-pihole/)
* [other strategy](https://www.howtogeek.com/167190/how-and-why-to-assign-the-.local-domain-to-your-raspberry-pi/)
* [Enable DHCP](https://discourse.pi-hole.net/t/how-do-i-use-pi-holes-built-in-dhcp-server-and-why-would-i-want-to/3026)
* [WPAD Catching](https://www.mielke.de/blog/Was-man-mit-dem-Pi-hole-noch-so-machen-kann--494/)
* [Hostnames](https://discourse.pi-hole.net/t/howto-using-pi-hole-as-lan-dns-server/533)
* [Enable IPv6 1](https://unix.stackexchange.com/questions/449412/how-to-get-pi-hole-to-work-with-ipv6)
* [Enable IPv6 2](https://adminforge.de/dns/pi-hole-ipv6-und-die-fritzbox/)

## Upgrading

### Portainer
* `docker stop portainer && docker rm portainer`
* `docker pull portainer/portainer-ce:latest`
* `docker run -d -p 9443:9443 --name=portainer --restart=always -v /var/run/docker.sock:/var/run/docker.sock -v portainer_data:/data portainer/portainer-ce:latest`

### PiHole
* Login to portainer: 192.168.1.5.9443
* "Recreate" on the pihole container and pull latest image

# More Sources:
## Basics
* [PiHole Installation from Scratch](https://www.myhelpfulguides.com/2018/07/15/install-pi-hole-raspbian-lite/)
* [Thomas Krenn - Securing a Debian Server](https://www.thomas-krenn.com/de/wiki/Absicherung_eines_Debian_Servers)
* [24/7 Configuration](https://www.elektronik-kompendium.de/sites/raspberry-pi/2002251.htm)
* [PiHole+Unbound](https://medium.com/@puhuresi/how-to-install-pi-hole-and-unbound-a-beginners-guide-285456141ed3)
* [More on Fail2Ban](https://www.digitalocean.com/community/tutorials/how-fail2ban-works-to-protect-services-on-a-linux-server)
* [Fixing Performance Issues](https://pi-hole.net/2018/02/02/why-some-pages-load-slow-when-using-pi-hole-and-how-to-fix-it/)

## Wireguard
* [Wireguard on the Go](https://www.reddit.com/r/pihole/comments/bl4ka8/guide_pihole_on_the_go_with_wireguard/)
* [Wireguard with PiHole DNS](https://www.reddit.com/r/pihole/comments/bnihyz/guide_how_to_install_wireguard_on_a_raspberry_pi/)
* [Wireguard](https://github.com/pirate/wireguard-docs)

## Pihole, Unbound & Docker 
* [More on PiHole Docker](https://github.com/pi-hole/docker-pi-hole)
* [PiHole Docker @ DockerHub](https://hub.docker.com/r/pihole/pihole)
* [PiHole Docker DHCP Issues](https://docs.pi-hole.net/docker/DHCP/)
* [Pihole + Unbound in Docker - bad?](https://github.com/chriscrowe/docker-pihole-unbound)
* [Official Securing Guide](https://www.raspberrypi.org/documentation/configuration/security.md)
