import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

class CreatePollState extends Equatable {
  final String category;
  final XFile? image;
  final Uint8List? imageBytes;
  final bool picking;
  final bool submitting;

  const CreatePollState({
    this.category = 'mood',
    this.image,
    this.imageBytes,
    this.picking = false,
    this.submitting = false,
  });

  bool get anonymous => category == 'hr_scenario';

  CreatePollState copyWith({String? category, bool? picking, bool? submitting}) => CreatePollState(
        category: category ?? this.category,
        image: image,
        imageBytes: imageBytes,
        picking: picking ?? this.picking,
        submitting: submitting ?? this.submitting,
      );

  CreatePollState withImage(XFile? file, Uint8List? bytes) =>
      CreatePollState(category: category, image: file, imageBytes: bytes, picking: false, submitting: submitting);

  @override
  List<Object?> get props => [category, image?.path, imageBytes?.length, picking, submitting];
}

/// Category, cover image and submission for a new poll (GR-06).
/// Option text fields live in the page so they can be disposed (GR-09).
class CreatePollCubit extends Cubit<CreatePollState> {
  final GroupRepository groups;
  final MediaRepository media;
  final String groupId;

  CreatePollCubit({required this.groups, required this.media, required this.groupId}) : super(const CreatePollState());

  void setCategory(String c) {
    if (pollCategories.containsKey(c)) emit(state.copyWith(category: c));
  }

  Future<void> pickImage() async {
    if (state.picking || state.submitting) return;
    emit(state.copyWith(picking: true));
    try {
      final file = await media.pickImage();
      if (isClosed) return;
      if (file == null) {
        emit(state.copyWith(picking: false));
        return;
      }
      final bytes = await file.readAsBytes();
      if (!isClosed) emit(state.withImage(file, bytes));
    } catch (_) {
      if (!isClosed) emit(state.copyWith(picking: false));
      rethrow;
    }
  }

  void removeImage() => emit(state.withImage(null, null));

  Future<void> submit({required String question, required List<String> options}) async {
    if (state.submitting) return;
    emit(state.copyWith(submitting: true));
    try {
      await groups.createPoll(
        groupId,
        question: question.trim(),
        category: state.category,
        options: [for (final o in options) o.trim()],
        image: state.image,
      );
    } finally {
      if (!isClosed) emit(state.copyWith(submitting: false));
    }
  }
}
