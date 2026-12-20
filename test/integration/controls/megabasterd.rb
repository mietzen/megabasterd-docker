title "MegaBasterd2 Integration Test"

describe processes(Regexp.new("/opt/app/bin/megabasterd2")) do
  it { should exist }
end
describe port(5800) do
  its('protocols') { should include 'tcp' }
  its('addresses') { should include '0.0.0.0' }
end
describe file('/opt/app/bin/megabasterd2') do
  it { should be_executable }
end
# Keyring must be initialized and unlocked (issue #86); the session bus is only
# reachable as the app user, so run the check via runuser with the cont-env.
describe file('/config/xdg/data/keyrings/login.keyring') do
  it { should exist }
end
describe command('runuser -u app -- sh -c \'export DBUS_SESSION_BUS_ADDRESS=$(tr "\\0" "\\n" < /proc/$(pgrep -x megabasterd2 | head -1)/environ | grep ^DBUS_SESSION_BUS_ADDRESS= | cut -d= -f2-); alias=$(dbus-send --session --print-reply --dest=org.freedesktop.secrets /org/freedesktop/secrets org.freedesktop.Secret.Service.ReadAlias string:default | sed -n "s/.*object path \\"\(.*\\)\\".*/\\1/p"); echo "alias=$alias"; dbus-send --session --print-reply --dest=org.freedesktop.secrets "$alias" org.freedesktop.DBus.Properties.Get string:org.freedesktop.Secret.Collection string:Locked\'') do
  its('exit_status') { should eq 0 }
  its('stdout') { should match %r{alias=/org/freedesktop/secrets/collection/} }
  its('stdout') { should match /boolean false/ }
end
describe command('wget -q -O /dev/null http://localhost:5800/') do
  its('exit_status') { should eq 0 }
end
# Guard against silently headless GUIs: every bundled Qt plugin must resolve
# all its shared libraries (on arm64 libqxcb.so needs libSM/libICE, without
# them Qt falls back to the offscreen plugin while the process still runs)
describe command('for f in /opt/app/plugins/platforms/*.so /opt/app/plugins/xcbglintegrations/*.so; do ldd "$f" 2>/dev/null | grep "not found" && echo "$f"; done; true') do
  its('stdout') { should eq '' }
end
