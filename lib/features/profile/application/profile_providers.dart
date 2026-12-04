import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heart_health_score/features/auth/application/auth_providers.dart';
import 'package:heart_health_score/features/profile/data/api_profile_repository.dart';
import 'package:heart_health_score/features/profile/domain/profile_repository.dart';
import 'package:heart_health_score/features/profile/domain/profile_data.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ApiProfileRepository(ref.watch(dioProvider));
});

/// The signed-in patient's profile (`GET /me/profile`).
///
/// - `data == null`  -> signed out, or signed in but onboarding not done
/// - rebuilds (refetches) when the signed-in user's id changes, so one
///   account never sees another's cached profile
/// - requires Riverpod >= 2.0 (AsyncNotifier)
final profileProvider =
AsyncNotifierProvider<ProfileController, UserProfile?>(ProfileController.new);

class ProfileController extends AsyncNotifier<UserProfile?> {
  @override
  Future<UserProfile?> build() async {
    // select(id) so the onboardingComplete/name copyWith on AppUser does
    // not trigger a refetch.
    final userId = ref.watch(currentUserProvider.select((u) => u?.id));
    if (userId == null) return null;
    return ref.watch(profileRepositoryProvider).fetch();
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(() => ref.read(profileRepositoryProvider).fetch());
  }

  /// Sends only the changed fields (keys from [ProfileKeys]); `null` clears.
  /// Throws [ProfileException] so the calling screen can show the message;
  /// on success the cached profile is replaced with the server's copy.
  Future<UserProfile> patch(Map<String, Object?> fields) async {
    final updated = await ref.read(profileRepositoryProvider).patch(fields);
    state = AsyncData(updated);

    // `name` renames the account, so keep AppUser in sync.
    final name = fields[ProfileKeys.name];
    final user = ref.read(currentUserProvider);
    if (name is String && name.trim().isNotEmpty && user != null) {
      ref.read(currentUserProvider.notifier).state = user.copyWith(name: name.trim());
    }
    return updated;
  }
}