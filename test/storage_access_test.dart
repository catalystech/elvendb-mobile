// Who may see what in Storage, pinned to the desktop's rules.
import 'package:elvendb/base/storage_access.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an administrator sees everything', () {
    const r = StorageRules(admin: true);
    expect(r.folder('any'), isTrue);
    expect(r.file(parent: null, createdBy: 'someone'), isTrue);
  });

  test('a folder kept to some roles, and what is inside it', () {
    const r = StorageRules(
      admin: false,
      me: 'me',
      myRoles: {'sales'},
      parents: {'hr': null, 'payslips': 'hr', 'deals': null, 'open': null},
      kept: {
        'hr': {'people'},
        'deals': {'sales', 'finance'},
      },
    );
    expect(r.folder('hr'), isFalse);
    // What is inside follows.
    expect(r.folder('payslips'), isFalse);
    expect(r.file(parent: 'payslips', createdBy: 'me'), isFalse);
    expect(r.folder('deals'), isTrue);
    expect(r.folder('open'), isTrue);
    expect(r.file(parent: 'open', createdBy: 'other'), isTrue);
  });

  test('a folder a file column files into follows that column', () {
    const r = StorageRules(
      admin: false,
      me: 'me',
      parents: {'contracts': null, 'signed': 'contracts', 'photos': null},
      bound: {'contracts': false, 'photos': true},
    );
    expect(r.folder('contracts'), isFalse);
    expect(r.folder('signed'), isFalse);
    expect(r.folder('photos'), isTrue);
  });

  test('files at the top are their uploader\'s alone', () {
    const r = StorageRules(admin: false, me: 'me', root: 'bucket');
    expect(r.file(parent: null, createdBy: 'me'), isTrue);
    expect(r.file(parent: 'bucket', createdBy: 'me'), isTrue);
    expect(r.file(parent: null, createdBy: 'other'), isFalse);
    expect(r.file(parent: 'bucket', createdBy: null), isFalse);
    // The top itself is no folder to be closed.
    expect(r.folder('bucket'), isTrue);
  });

  test('a folder inside itself does not go round for ever', () {
    const r = StorageRules(admin: false, parents: {'a': 'b', 'b': 'a'});
    expect(r.folder('a'), isTrue);
  });
}
