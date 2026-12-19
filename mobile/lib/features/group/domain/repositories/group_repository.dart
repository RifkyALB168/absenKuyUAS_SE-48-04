import '../entities/ukm.dart';

abstract class GroupRepository {
  Future<List<Ukm>> getMyGroups();

  Future<List<UkmMember>> getMembers(int groupId);

  Future<void> revokeMember({required int groupId, required int userId});
}
