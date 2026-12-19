import '../entities/deletion_request.dart';

abstract interface class ProfileRepository {
  Future<DeletionRequestResult> submitDeletionRequest({String? reason});

  Future<void> logout();
}
