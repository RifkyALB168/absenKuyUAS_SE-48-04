import '../entities/invitation.dart';
import '../entities/ukm.dart';

abstract class GroupRepository {
  Future<List<Ukm>> getMyGroups();

  Future<List<UkmMember>> getMembers(int groupId);

  Future<void> revokeMember({required int groupId, required int userId});

  Future<List<Invitation>> getInvitations(int groupId);

  Future<void> invite({required int groupId, required String email});

  Future<void> revokeInvitation({
    required int groupId,
    required int invitationId,
  });

  Future<InvitationPreview> previewInvitation(String token);

  Future<void> acceptInvitation(String token);
}
