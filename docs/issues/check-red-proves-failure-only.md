# check-red.sh proves a test can fail, not that it tests the right thing

`scripts/check-red.sh` deletes the covered artifacts in a copy and requires the test to fail. A test can still check the wrong thing and pass that bar. Read the tests.
