import 'package:elvendb/apps/hr/leave_repo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a type for everyone is offered to everyone', () {
    for (final whom in [null, '', 'everyone', 'other']) {
      for (final gender in [null, '', 'female', 'male', 'other']) {
        expect(LeaveRepo.applies(whom, gender), isTrue);
      }
    }
  });

  test('a type for women or for men is kept from the other', () {
    expect(LeaveRepo.applies('female', 'female'), isTrue);
    expect(LeaveRepo.applies('female', 'male'), isFalse);
    expect(LeaveRepo.applies('male', 'male'), isTrue);
    expect(LeaveRepo.applies('male', 'female'), isFalse);
  });

  test('someone with no gender on record is kept from nothing', () {
    for (final gender in [null, '', 'other']) {
      expect(LeaveRepo.applies('female', gender), isTrue);
      expect(LeaveRepo.applies('male', gender), isTrue);
    }
  });
}
