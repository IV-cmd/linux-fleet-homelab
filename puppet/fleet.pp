# Standalone puppet manifest for web1 and node3: the same baseline tasks as
# the ansible equivalent, so the two tools can be compared honestly.
# Apply with: sudo /opt/puppetlabs/bin/puppet apply fleet.pp

package { 'nmap-ncat':
  ensure => present,
}

user { 'puppettest':
  ensure     => present,
  shell      => '/bin/bash',
  managehome => true,
}

file { '/etc/motd':
  ensure  => file,
  content => "managed by puppet on ${facts['networking']['fqdn']} — hands off, edits will be reverted\n",
}

service { 'chronyd':
  ensure => running,
  enable => true,
}
