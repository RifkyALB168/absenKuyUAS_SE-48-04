import 'dart:io';

import 'package:equatable/equatable.dart';

import '../../domain/attendance_check.dart';
import '../../domain/repositories/attendance_repository.dart';

class SelfieState extends Equatable {
  const SelfieState({
    this.photo,
    this.isBusy = false,
    this.error,
    this.issue,
    this.isSubmitting = false,
    this.retrying = false,
    this.submitted = false,
    this.submitBlock,
  });

  final File? photo;
  final bool isBusy;
  final String? error;
  final AttendanceBlocked? issue;
  final bool isSubmitting;
  final bool retrying;
  final bool submitted;
  final AttendanceSubmitBlock? submitBlock;

  bool get isFinished => submitted || submitBlock != null;

  @override
  List<Object?> get props => [
    photo?.path,
    isBusy,
    error,
    issue,
    isSubmitting,
    retrying,
    submitted,
    submitBlock,
  ];
}
