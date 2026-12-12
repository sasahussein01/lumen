import 'package:flutter_test/flutter_test.dart';

import 'package:lumen/data/github_device.dart';

void main() {
  test('a code response is parsed', () {
    final GithubCode code = GithubDevice.parseCode(
      '{"device_code":"dc123","user_code":"AB12-CD34",'
      '"verification_uri":"https://github.com/login/device",'
      '"expires_in":900,"interval":5}',
    );
    expect(code.deviceCode, 'dc123');
    expect(code.userCode, 'AB12-CD34');
    expect(code.uri, 'https://github.com/login/device');
    expect(code.interval, 5);
    expect(code.expiresIn, 900);
  });

  test('a token response is a success', () {
    final GithubPoll poll = GithubDevice.parsePoll(
      '{"access_token":"gho_x","scope":"repo"}',
    );
    expect(poll.ok, isTrue);
    expect(poll.token, 'gho_x');
    expect(poll.scope, 'repo');
  });

  test('pending and slow_down are reasons to keep waiting', () {
    expect(
      GithubDevice.parsePoll('{"error":"authorization_pending"}').ok,
      isFalse,
    );
    expect(
      GithubDevice.parsePoll('{"error":"authorization_pending"}').error,
      'authorization_pending',
    );
    expect(
      GithubDevice.parsePoll('{"error":"slow_down"}').error,
      'slow_down',
    );
  });

  test('a refusal and an expiry are terminal', () {
    expect(GithubDevice.parsePoll('{"error":"access_denied"}').ok, isFalse);
    expect(GithubDevice.parsePoll('{"error":"expired_token"}').ok, isFalse);
  });

  test('the client id is the one for this app, and no secret exists', () {
    expect(GithubDevice.clientId, 'Ov23liX0NY3iz4U0N22W');
    expect(GithubDevice.scope, 'repo');
  });
}
