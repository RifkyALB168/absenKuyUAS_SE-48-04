import '../entities/join_request.dart';
import '../entities/ukm.dart';

abstract class GroupRepository {
  Future<List<Ukm>> getMyGroups();

  Future<List<UkmMember>> getMembers(int groupId);

  Future<void> revokeMember({required int groupId, required int userId});

  /// Kode UKM permanen untuk Pengurus. Server tidak menggantinya saat dibaca.
  Future<JoinCode> getJoinCode(int groupId);

  /// Nama UKM dari kode, tanpa membuat permintaan.
  Future<JoinCodePreview> lookupJoinCode(String code);

  /// Mengirim permintaan bergabung setelah pengguna mengonfirmasi.
  Future<MyJoinRequest> submitJoinRequest(String code);

  Future<List<MyJoinRequest>> getMyJoinRequests();

  /// Permintaan yang menunggu keputusan Pengurus UKM [groupId].
  Future<List<GroupJoinRequest>> getJoinRequests(int groupId);

  Future<void> decideJoinRequest({
    required int groupId,
    required int requestId,
    required bool approve,
  });
}
