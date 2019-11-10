# [PiHole Installation from Scratch](https://www.myhelpfulguides.com/2018/07/15/install-pi-hole-raspbian-lite/)
* Buy Pi, prepare SD Card, enable SSH, change PW, update, wget basic-install.sh, pihole setup, DoH, Log2ram

# [Security settings](https://github.com/imthenachoman/How-To-Secure-A-Linux-Server)
1. SSH Keys
# [fail2ban](http://kamilslab.com/2016/12/11/how-to-install-fail2ban-on-the-raspberry-pi/)

# [log2ram](https://github.com/azlux/log2ram)

# [wireguard](https://github.com/pirate/wireguard-docs)
* Install, enable forwarding, setup iptables, 
* wg genkey, wg pubkey
  * wg genkey | tee peer1_privatekey | wg pubkey > peer1_publickey
  * wg genkey | tee server_privatekey | wg pubkey > server_publickey
* /etc/wireguard/wg0.conf
* wg-quick up /etc/wireguard/wg0.conf


## More Sources:
* [Wireguard on the Go](https://www.reddit.com/r/pihole/comments/bl4ka8/guide_pihole_on_the_go_with_wireguard/)
* [Wireguard with PiHole DNS](https://www.reddit.com/r/pihole/comments/bnihyz/guide_how_to_install_wireguard_on_a_raspberry_pi/)
* [Raspi Wireguard](https://github.com/adrianmihalko/raspberrypiwireguard/blob/master/README.md)
