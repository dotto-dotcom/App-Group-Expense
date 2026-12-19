import 'dart:math';

import 'package:app_group_expense/features/auth/auth_service.dart';
import 'package:app_group_expense/features/groups/group_service.dart';
import 'package:app_group_expense/models/group.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Invite code (A5, A6)', () {
    test('generated codes have 6 characters from the allowed alphabet', () {
      final rng = Random(42);
      for (var i = 0; i < 200; i++) {
        final code = GroupService.generateInviteCode(rng);
        expect(code.length, GroupService.inviteCodeLength);
        expect(GroupService.isValidInviteCode(code), isTrue, reason: code);
      }
    });

    test('codes never contain look-alike characters 0 O 1 I L', () {
      final rng = Random(7);
      for (var i = 0; i < 200; i++) {
        final code = GroupService.generateInviteCode(rng);
        expect(code, isNot(matches(RegExp('[0O1IL]'))));
      }
    });

    test('normalize uppercases and removes spaces and dashes', () {
      expect(GroupService.normalizeInviteCode(' ab3-k9 x '), 'AB3K9X');
    });

    test('invite link and message contain the code and group name', () {
      const group = Group(
        id: 'g1',
        name: 'Phòng 302',
        ownerId: 'u1',
        memberIds: ['u1'],
        inviteCode: 'AB3K9X',
      );
      expect(
        GroupService.inviteLink('AB3K9X'),
        'https://app-group-expense.web.app/join/AB3K9X',
      );
      final message = GroupService.inviteMessage(group);
      expect(message, contains('Phòng 302'));
      expect(message, contains('/join/AB3K9X'));
    });

    test('invalid codes are rejected', () {
      expect(GroupService.isValidInviteCode('ABC'), isFalse);
      expect(GroupService.isValidInviteCode('ABCDEFG'), isFalse);
      expect(GroupService.isValidInviteCode('ABC10O'), isFalse);
      expect(GroupService.isValidInviteCode('abcdef'), isFalse);
    });
  });

  group('Validators (A1, A5)', () {
    test('group name', () {
      expect(GroupService.validateGroupName(''), isNotNull);
      expect(GroupService.validateGroupName('   '), isNotNull);
      expect(GroupService.validateGroupName('a' * 51), isNotNull);
      expect(GroupService.validateGroupName('Phòng 302'), isNull);
    });

    test('email', () {
      expect(AuthValidators.email(''), isNotNull);
      expect(AuthValidators.email('abc'), isNotNull);
      expect(AuthValidators.email('a@b'), isNotNull);
      expect(AuthValidators.email(' hoang@gmail.com '), isNull);
    });

    test('password needs at least 6 characters', () {
      expect(AuthValidators.password('12345'), isNotNull);
      expect(AuthValidators.password('123456'), isNull);
    });

    test('display name', () {
      expect(AuthValidators.displayName(''), isNotNull);
      expect(AuthValidators.displayName('a' * 41), isNotNull);
      expect(AuthValidators.displayName('Hoàng'), isNull);
    });
  });
}
