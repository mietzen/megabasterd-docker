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
