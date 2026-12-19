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
describe command('wget -q -O /dev/null http://localhost:5800/') do
  its('exit_status') { should eq 0 }
end
# Guard against silently headless GUIs: every bundled Qt plugin must resolve
# all its shared libraries (on arm64 libqxcb.so needs libSM/libICE, without
# them Qt falls back to the offscreen plugin while the process still runs)
describe command('for f in /opt/app/plugins/platforms/*.so /opt/app/plugins/xcbglintegrations/*.so; do ldd "$f" 2>/dev/null | grep "not found" && echo "$f"; done; true') do
  its('stdout') { should eq '' }
end
