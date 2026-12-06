import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/search_people_cubit.dart';

/// Search people by name, username or email (PF-06).
class SearchPeoplePage extends StatelessWidget {
  const SearchPeoplePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SearchPeopleCubit(context.repos, context.uid),
      child: const _SearchView(),
    );
  }
}

class _SearchView extends StatefulWidget {
  const _SearchView();
  @override
  State<_SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<_SearchView> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _clear() {
    _query.clear();
    context.read<SearchPeopleCubit>().onQueryChanged('');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 0,
        leading: IconButton(icon: const Icon(OLIcons.back), tooltip: tr('Back'), onPressed: () => Navigator.pop(context)),
        title: Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: TextField(
            controller: _query,
            autofocus: true,
            textInputAction: TextInputAction.search,
            style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.text),
            decoration: InputDecoration(
              hintText: tr('Name, @username or email'),
              prefixIcon: const Icon(OLIcons.search),
              suffixIcon: _query.text.isEmpty
                  ? null
                  : IconButton(icon: const Icon(OLIcons.close), tooltip: tr('Clear search'), onPressed: _clear),
            ),
            onChanged: (v) {
              context.read<SearchPeopleCubit>().onQueryChanged(v);
              setState(() {});
            },
            onSubmitted: (_) => context.read<SearchPeopleCubit>().retry(),
          ),
        ),
      ),
      body: BlocBuilder<SearchPeopleCubit, SearchPeopleState>(
        builder: (context, s) {
          if (s.query.isEmpty) {
            return OLEmptyState(
              icon: OLIcons.search,
              title: tr('Find people'),
              message: tr('Search by name, @username or email to add friends and start chatting.'),
            );
          }
          if (s.loading && s.results.isEmpty) return const OLLoadingList(count: 5, itemHeight: 64);
          if (s.error != null) {
            return OLErrorView(message: s.error!, onRetry: context.read<SearchPeopleCubit>().retry);
          }
          if (s.results.isEmpty) {
            return OLEmptyState(
              icon: OLIcons.search,
              title: tr('No results'),
              message: tr('Nobody matches "{q}". Check the spelling or try a username.', {'q': s.query}),
              actionLabel: tr('Clear search'),
              onAction: _clear,
            );
          }
          return Column(
            children: [
              if (s.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: ListView.builder(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: s.results.length,
                  itemBuilder: (_, i) {
                    final p = s.results[i];
                    return _ResultRow(profile: p, relation: s.relations[p.uid] ?? Relation.none, busy: s.busy.contains(p.uid));
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  final PublicProfile profile;
  final Relation relation;
  final bool busy;
  const _ResultRow({required this.profile, required this.relation, required this.busy});

  Future<void> _open(BuildContext context) async {
    final cubit = context.read<SearchPeopleCubit>();
    await AppNav.toUser(context, profile.uid);
    cubit.refreshRelations();
  }

  Future<void> _add(BuildContext context) async {
    final err = await context.read<SearchPeopleCubit>().add(profile.uid);
    if (!context.mounted) return;
    showOLSnack(context, err ?? tr('Friend request sent to {name}', {'name': profile.name}));
  }

  Widget? _action(BuildContext context) {
    switch (relation) {
      case Relation.none:
        return OLButton(tr('Add'), expand: false, loading: busy, onPressed: () => _add(context));
      case Relation.requestSent:
        return OLButton.outline(tr('Requested'), expand: false, onPressed: null);
      case Relation.requestReceived:
        return OLButton.outline(tr('Respond'), expand: false, onPressed: () => _open(context));
      case Relation.friends:
        return OLButton.quiet(
          tr('Message'),
          onPressed: () => AppNav.toChat(context, chatIdFor(context.uid, profile.uid), profile.uid),
        );
      case Relation.self:
        return OLTag(tr('You'));
      case Relation.blocked:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final parts = [
      profile.username,
      tr(profile.roleLabel),
      if (profile.organization.isNotEmpty) profile.organization,
    ];
    return OLListItem(
      leading: OLAvatar(name: profile.name, url: profile.profilePicUrl),
      title: profile.name,
      subtitle: parts.join(' · '),
      trailing: _action(context),
      onTap: () => _open(context),
    );
  }
}
