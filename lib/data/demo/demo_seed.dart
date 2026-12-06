// Seed data for demo mode. The password for every demo account is "demo1234".

import '../models/models.dart';
import 'demo_store.dart';

const demoPassword = 'demo1234';

const uidAlex = 'u_alex';
const uidSarah = 'u_sarah';
const uidJohn = 'u_john';
const uidPriya = 'u_priya';

void seedDemoStore(DemoStore s) {
  final now = DateTime.now();
  DateTime ago({int d = 0, int h = 0, int m = 0}) => now.subtract(Duration(days: d, hours: h, minutes: m));

  // Users ------------------------------------------------------------------
  void user(String uid, String name, String username, String email, UserRole role, String org, int age, String bio,
      {DateTime? lastSeen}) {
    s.users[uid] = AppUser(uid: uid, email: email, age: age, emailVerified: true, hasSeenWalkthrough: true);
    s.profiles[uid] = PublicProfile(
      uid: uid,
      name: name,
      username: username,
      bio: bio,
      role: role,
      organization: org,
      lastSeen: lastSeen,
    );
    s.passwords[email.toLowerCase()] = demoPassword;
  }

  user(uidAlex, 'Alex Rivera', '@alex_riv', 'alex@college.edu', UserRole.student, 'Stanford University', 22,
      'CS senior. Compilers by day, coffee by night.');
  user(uidSarah, 'Sarah Chen', '@sarah_c', 'sarah@office.com', UserRole.employee, 'TechSphere', 28,
      'Product designer at TechSphere. Cold brew enthusiast.',
      lastSeen: now);
  user(uidJohn, 'John Doe', '@johnny_d', 'john@work.com', UserRole.employee, 'TechSphere', 34,
      'Engineering manager. Ask me about on-call stories.',
      lastSeen: ago(h: 3));
  user(uidPriya, 'Priya Sharma', '@priya_s', 'priya@office.com', UserRole.employee, 'TechSphere', 26,
      'Frontend engineer and book club host.',
      lastSeen: ago(m: 20));

  void befriend(String a, String b) {
    s.users[a] = s.users[a]!.copyWith(friends: [...s.users[a]!.friends, b]);
    s.users[b] = s.users[b]!.copyWith(friends: [...s.users[b]!.friends, a]);
    s.friendRequests['${a}_$b'] = FriendRequest(
      id: '${a}_$b',
      from: a,
      to: b,
      fromName: s.profiles[a]!.name,
      status: RequestStatus.accepted,
      createdAt: ago(d: 30),
    );
  }

  befriend(uidAlex, uidSarah);
  befriend(uidAlex, uidJohn);
  befriend(uidSarah, uidJohn);
  s.friendRequests['${uidPriya}_$uidAlex'] = FriendRequest(
    id: '${uidPriya}_$uidAlex',
    from: uidPriya,
    to: uidAlex,
    fromName: 'Priya Sharma',
    createdAt: ago(h: 1),
  );

  // Posts ------------------------------------------------------------------
  PostRec post(String id, String author, String text, DateTime at, {int likeBase = 0, String mediaUrl = ''}) {
    final p = s.profiles[author]!;
    final rec = PostRec(
      Post(
        id: id,
        authorId: author,
        authorName: p.name,
        authorAvatar: p.profilePicUrl,
        authorRole: p.role.name,
        authorOrg: p.organization,
        text: text,
        mediaType: mediaUrl.isEmpty ? MediaType.none : MediaType.image,
        mediaUrl: mediaUrl,
        createdAt: at,
      ),
      likeBase: likeBase,
    );
    s.posts.add(rec);
    return rec;
  }

  Comment comment(String id, String author, String text, DateTime at) {
    final p = s.profiles[author]!;
    return Comment(id: id, authorId: author, authorName: p.name, authorAvatar: p.profilePicUrl, text: text, createdAt: at);
  }

  final p1 = post('p_alex_1', uidAlex,
      'Finally got the compiler project to pass every test. Three weeks of parser bugs, and worth it.', ago(h: 2),
      likeBase: 9, mediaUrl: 'https://picsum.photos/seed/compiler/800/600');
  p1.likes[uidSarah] = ago(h: 1, m: 40);
  p1.likes[uidJohn] = ago(h: 1);
  p1.comments.add(comment('c_1', uidSarah, 'Parser bugs are the worst. Congratulations!', ago(h: 1, m: 35)));
  p1.comments.add(comment('c_2', uidJohn, 'Ship it. Then write the blog post.', ago(m: 50)));

  final p2 = post('p_sarah_1', uidSarah, 'Cold brew is the only reason I survived the sprint review.', ago(h: 5), likeBase: 14);
  p2.likes[uidAlex] = ago(h: 4);
  p2.likes[uidJohn] = ago(h: 4, m: 30);
  p2.comments.add(comment('c_3', uidJohn, 'You were very calm about the demo crashing.', ago(h: 4, m: 10)));

  final p3 = post('p_john_1', uidJohn,
      'Reminder to everyone on call this weekend: the runbook is your friend. Read it before you need it.', ago(d: 1, h: 2),
      likeBase: 6);
  p3.likes[uidSarah] = ago(d: 1);
  p3.comments.add(comment('c_4', uidAlex, 'Saving this for my internship.', ago(h: 20)));

  for (final uid in s.profiles.keys.toList()) {
    final n = s.posts.where((r) => r.post.authorId == uid).length;
    final f = s.users[uid]!.friends.length;
    s.profiles[uid] = s.profiles[uid]!.copyWith(postCount: n, friendCount: f);
  }

  // Groups -----------------------------------------------------------------
  GroupMember member(String uid, GroupRole role) =>
      GroupMember(uid: uid, role: role, name: s.profiles[uid]!.name, avatar: s.profiles[uid]!.profilePicUrl);

  final ui = GroupRec(
      id: 'g_techsphere_ui', name: 'TechSphere UI Team', type: 'Office/Company', ownerId: uidSarah, isOpen: false, createdAt: ago(d: 60));
  ui.members[uidSarah] = member(uidSarah, GroupRole.owner);
  ui.members[uidJohn] = member(uidJohn, GroupRole.admin);
  ui.members[uidAlex] = member(uidAlex, GroupRole.member);
  ui.announcements.add(Announcement(
    id: 'a_1',
    authorId: uidSarah,
    authorName: 'Sarah Chen',
    title: 'Design review moved to Thursday',
    content: 'The design review is now on Thursday at 3 pm in the Orion room. Please bring the latest prototypes.',
    createdAt: ago(h: 6),
  ));
  Poll poll(String id, String q, String cat, List<String> options, List<int> counts, String creator, DateTime at) => Poll(
        id: id,
        groupId: ui.id,
        question: q,
        category: cat,
        options: options,
        voteCounts: {for (var i = 0; i < counts.length; i++) '$i': counts[i]},
        totalVotes: counts.fold(0, (a, b) => a + b),
        creatorId: creator,
        anonymous: cat == 'hr_scenario',
        createdAt: at,
      );
  ui.polls.add(PollRec(poll('poll_1', 'How is your week going?', 'mood',
      ['Great', 'Busy but fine', 'Running on coffee', 'Send help'], [4, 7, 9, 2], uidSarah, ago(h: 8))));
  ui.polls.add(PollRec(poll('poll_2', 'Should we adopt a 4-day week?', 'employee_vs_management',
      ['Yes, right away', 'Try a pilot first', 'No, keep five days'], [12, 8, 3], uidJohn, ago(d: 1))));
  ui.polls.add(PollRec(poll('poll_3', 'Is leadership approachable when issues arise?', 'hr_scenario',
      ['Always', 'Sometimes', 'Rarely', 'Never'], [5, 9, 4, 1], uidJohn, ago(d: 2))));
  s.groups[ui.id] = ui;

  final cs = GroupRec(id: 'g_stanford_cs', name: 'Stanford CS 2026', type: 'College', ownerId: uidAlex, isOpen: true, createdAt: ago(d: 90));
  cs.members[uidAlex] = member(uidAlex, GroupRole.owner);
  cs.announcements.add(Announcement(
    id: 'a_2',
    authorId: uidAlex,
    authorName: 'Alex Rivera',
    title: 'Study group for the compilers final',
    content: 'Library room 2B, Sunday at 10 am. Bring past papers.',
    createdAt: ago(d: 2),
  ));
  s.groups[cs.id] = cs;

  final book = GroupRec(id: 'g_book_club', name: "Priya's Book Club", type: 'Office/Company', ownerId: uidPriya, isOpen: false, createdAt: ago(d: 20));
  book.members[uidPriya] = member(uidPriya, GroupRole.owner);
  book.members[uidSarah] = member(uidSarah, GroupRole.member);
  s.groups[book.id] = book;
  s.invites[uidAlex] = {
    book.id: GroupInvite(groupId: book.id, groupName: book.name, invitedBy: uidPriya, invitedByName: 'Priya Sharma'),
  };

  // Confessions --------------------------------------------------------------
  final c1 = ConfessionRec(
    id: 'cf_1',
    text: 'My boss presented my redesign to the leadership team as his own idea. I smiled and nodded through the whole meeting.',
    avatarSeed: 'owl',
    ownerUid: uidSarah,
    savedToActivity: true,
    createdAt: ago(h: 3),
    reactionBase: {'sad': 11, 'handshake': 23, 'fire': 4},
  );
  c1.reactionsBy[uidJohn] = 'handshake';
  c1.comments.add(Comment(
    id: 'cc_1',
    authorId: '',
    authorName: DemoStore.pseudonymFor(uidJohn, 'cf_1'),
    authorAvatar: '',
    text: 'Keep the version history. It will matter one day.',
    createdAt: ago(h: 2),
  ));
  final c2 = ConfessionRec(
    id: 'cf_2',
    text: 'I wrote a long message criticising a slide deck and sent it straight to the person who made it instead of my friend.',
    avatarSeed: 'fox',
    ownerUid: uidJohn,
    savedToActivity: false,
    createdAt: ago(d: 1),
    reactionBase: {'laugh': 31, 'skull': 18, 'sad': 2},
  );
  c2.reactionsBy[uidSarah] = 'skull';
  s.confessions.addAll([c1, c2]);
  s.savedConfessions[uidSarah] = [SavedConfession(id: c1.id, text: c1.text, createdAt: c1.createdAt)];

  // Chats --------------------------------------------------------------------
  final ch1 = s.ensureChat(uidAlex, uidSarah);
  s.addMessage(ch1, uidSarah, MessageType.system, text: 'You are now friends. Say hello.', at: ago(d: 30));
  s.addMessage(ch1, uidAlex, MessageType.text, text: 'Thanks for the feedback on my portfolio!', at: ago(h: 3));
  s.addMessage(ch1, uidSarah, MessageType.text, text: 'Any time. The case study section is really strong.', at: ago(h: 2, m: 50));
  s.addMessage(ch1, uidAlex, MessageType.text, text: 'Coffee on Friday?', at: ago(h: 2, m: 45));
  s.addMessage(ch1, uidSarah, MessageType.text, text: 'Yes! Usual place at 4?', at: ago(m: 25));
  ch1.unread[uidAlex] = 1;
  ch1.unread[uidSarah] = 0;
  for (final m in ch1.messages.toList()) {
    final i = ch1.messages.indexOf(m);
    if (m.senderId == uidSarah && m.text != 'Yes! Usual place at 4?') ch1.messages[i] = m.copyWith(seen: true);
    if (m.senderId == uidAlex) ch1.messages[i] = m.copyWith(seen: true);
  }

  final ch2 = s.ensureChat(uidSarah, uidJohn);
  s.addMessage(ch2, uidJohn, MessageType.system, text: 'You are now friends. Say hello.', at: ago(d: 30));
  s.addMessage(ch2, uidJohn, MessageType.text, text: 'Can you share the Thursday review deck?', at: ago(h: 5));
  s.addMessage(ch2, uidSarah, MessageType.text, text: 'Uploading it now.', at: ago(h: 4, m: 55));
  ch2.unread[uidSarah] = 0;
  ch2.unread[uidJohn] = 0;
  for (var i = 0; i < ch2.messages.length; i++) {
    ch2.messages[i] = ch2.messages[i].copyWith(seen: true);
  }
  s.ensureChat(uidAlex, uidJohn);
  s.addMessage(s.chats[chatIdFor(uidAlex, uidJohn)]!, uidAlex, MessageType.system,
      text: 'You are now friends. Say hello.', at: ago(d: 30));

  // Notifications for Alex -----------------------------------------------------
  s.notifications[uidAlex] = [
    AppNotification(
      id: 'n_seed_1',
      type: 'friend_request',
      title: 'Someone wants to connect',
      body: 'Priya Sharma sent you a friend request.',
      data: const {'requestId': '${uidPriya}_$uidAlex', 'userId': uidPriya},
      createdAt: ago(h: 1),
    ),
    AppNotification(
      id: 'n_seed_2',
      type: 'like',
      title: 'Someone liked your post',
      body: 'Sarah Chen liked your post.',
      data: const {'postId': 'p_alex_1', 'userId': uidSarah},
      createdAt: ago(h: 1, m: 40),
    ),
    AppNotification(
      id: 'n_seed_3',
      type: 'announcement',
      title: 'Your boss has spoken',
      body: 'TechSphere UI Team: Design review moved to Thursday',
      data: const {'groupId': 'g_techsphere_ui'},
      read: true,
      createdAt: ago(h: 6),
    ),
  ];

  // Drafts -------------------------------------------------------------------
  s.drafts[uidAlex] = [
    MailDraft(
      id: 'd_1',
      originalText: 'need extension on assignment, was sick',
      refinedText:
          'Dear Professor,\n\nI am writing to request a short extension on the current assignment. I was unwell for most of this week and could not complete it on time.\n\nThanks and regards,\nAlex Rivera',
      tone: 'Polite Extension',
      category: 'extension',
      updatedAt: ago(d: 1),
    ),
  ];
}
