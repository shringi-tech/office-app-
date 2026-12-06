import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/session/session_cubit.dart';

enum AccountBusy { none, signingOut, deleting }

class AccountState extends Equatable {
  final AccountBusy busy;
  const AccountState({this.busy = AccountBusy.none});
  @override
  List<Object?> get props => [busy];
}

/// Log out and account deletion from the Settings tab (AU-10, AU-12).
class AccountCubit extends Cubit<AccountState> {
  final Repos repos;
  final SessionCubit session;
  AccountCubit(this.repos, this.session) : super(const AccountState());

  bool get isGoogleUser => repos.auth.isGoogleUser;

  /// Returns an error message, or null on success.
  Future<String?> signOut() => _run(AccountBusy.signingOut, session.signOut);

  /// Returns an error message, or null on success.
  Future<String?> deleteAccount({String? password}) =>
      _run(AccountBusy.deleting, () => repos.auth.deleteAccount(password: password));

  Future<String?> _run(AccountBusy kind, Future<void> Function() action) async {
    if (state.busy != AccountBusy.none) return null;
    emit(AccountState(busy: kind));
    try {
      await action();
      return null;
    } catch (e) {
      return errorText(e);
    } finally {
      if (!isClosed) emit(const AccountState());
    }
  }
}
