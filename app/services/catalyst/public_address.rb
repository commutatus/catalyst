require "ipaddr"
require "socket"

module Catalyst
  # Shared by every fetch of a URL chosen by a client, so they all refuse the same internal addresses.
  module PublicAddress
    BLOCKED_NETWORKS = %w[
      0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.0.0.0/24
      192.0.2.0/24 192.88.99.0/24 192.168.0.0/16 198.18.0.0/15 198.51.100.0/24 203.0.113.0/24
      224.0.0.0/4 240.0.0.0/4
      ::/128 ::1/128 64:ff9b::/96 64:ff9b:1::/48 100::/64 2001::/23 2001:db8::/32 2002::/16
      fc00::/7 fe80::/10 fec0::/10 ff00::/8
    ].map { |cidr| IPAddr.new(cidr) }.freeze
    RESOLVE_TIMEOUT = 2

    class << self
      def resolve(host, port)
        Addrinfo.getaddrinfo(host.delete_prefix("[").delete_suffix("]"), port, nil, :STREAM, timeout: RESOLVE_TIMEOUT)
          .map { |addrinfo| IPAddr.new(addrinfo.ip_address.split("%").first) }.uniq
      rescue IPAddr::InvalidAddressError, IO::TimeoutError => e
        raise SocketError, e.message
      end

      def public?(ip)
        ip = ip.native if ip.ipv4_mapped? || ip.ipv4_compat?
        !ip.private? && !ip.loopback? && !ip.link_local? && BLOCKED_NETWORKS.none? { |network| network.include?(ip) }
      rescue IPAddr::InvalidAddressError
        false
      end
    end
  end
end
