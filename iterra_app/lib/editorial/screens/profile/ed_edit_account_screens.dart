import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/validators.dart';
import '../../../data/photos/photo_issue.dart';
import '../../../data/photos/photo_services.dart';
import '../../../data/remote/api_exception.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../features/onboarding/presentation/controllers/live_session_controller.dart';
import '../../../features/onboarding/presentation/controllers/session_controller.dart';
import '../../../shared/widgets/dialogs/wilaya_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/inputs/app_text_field.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_text.dart';

LiveSessionController _session(BuildContext context) => context.read<SessionController>() as LiveSessionController;

/// My public card: photo, name, username, wilaya and a few words. The
/// backend stores it, and only for the person signed in.
class EdEditProfileScreen extends StatefulWidget {
  const EdEditProfileScreen({super.key});

  @override
  State<EdEditProfileScreen> createState() => _EdEditProfileScreenState();
}

class _EdEditProfileScreenState extends State<EdEditProfileScreen> {
  static const _maxBio = 300;
  static final _usernameRule = RegExp(r'^[a-z0-9._]{3,24}$');

  final _form = GlobalKey<FormState>();
  late final _me = _session(context).me!.profile;
  late final _name = TextEditingController(text: _me.displayName);
  late final _username = TextEditingController(text: _me.username);
  late final _bio = TextEditingController(text: _me.bio);
  late String _wilayaId = _me.wilayaId;
  late String _avatar = _me.avatarUrl ?? '';
  bool _uploading = false;
  String? _usernameError;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final photos = context.read<PhotoServices?>();
    if (photos == null || _uploading) return;
    final s = context.stringsNow;
    setState(() => _uploading = true);
    String? problem;
    try {
      final paths = await photos.picker.pick(limit: 1);
      if (paths.isNotEmpty) {
        final id = 'avatar_${DateTime.now().microsecondsSinceEpoch}';
        final image = await photos.uploader.upload(paths.first, photoId: id);
        if (mounted) setState(() => _avatar = image.secureUrl);
      }
    } on PhotoException catch (e) {
      problem = s.photoIssue(e.issue);
    } on ApiException catch (e) {
      problem = s.apiError(e);
    }
    if (!mounted) return;
    setState(() => _uploading = false);
    if (problem != null) AppToast.show(context, problem, icon: AppIcons.warn);
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final s = context.stringsNow;
    final session = _session(context);
    final username = _username.text.trim().toLowerCase();
    final changes = <String, Object?>{
      if (_name.text.trim() != _me.displayName) 'display_name': _name.text.trim(),
      if (username != _me.username) 'username': username,
      if (_bio.text.trim() != _me.bio) 'bio': _bio.text.trim(),
      if (_wilayaId != _me.wilayaId) 'wilaya_id': _wilayaId,
      if (_avatar != (_me.avatarUrl ?? '')) 'avatar_url': _avatar,
    };
    if (changes.isEmpty) return context.pop();
    setState(() => _usernameError = _error = null);
    final saved = await session.update(changes);
    if (!mounted) return;
    if (saved) {
      AppToast.show(context, s.changesSaved);
      return context.pop();
    }
    final error = session.lastError;
    setState(() => error?.code == 'username_taken' ? _usernameError = s.usernameTaken : _error = error == null ? null : s.apiError(error));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final v = Validators(s);
    final busy = (context.watch<SessionController>() as LiveSessionController).busy;
    final wilaya = context.read<ReferenceRepository>().wilaya(_wilayaId);
    return EdPage(
      kicker: s.editProfile,
      headline: s.editProfileHeadline,
      body: s.editProfileBody,
      bottomBar: EdBottomBar(children: [
        Expanded(child: EdButton(label: busy ? s.saving : s.saveChanges, expand: true, onPressed: busy || _uploading ? null : _save)),
      ]),
      children: [
        Row(children: [
          Stack(alignment: Alignment.center, children: [
            Opacity(opacity: _uploading ? .4 : 1, child: Avatar(asset: _avatar, name: _name.text, size: 96)),
            if (_uploading) CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel),
          ]),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              EdButton(label: s.changePhoto, icon: AppIcons.image, height: 44, style: EdButtonStyle.outline, onPressed: _uploading ? null : _pickPhoto),
              if (_avatar.isNotEmpty) EdLabelButton(label: s.removeProfilePhoto, color: ed.c.ink3, onTap: () => setState(() => _avatar = '')),
            ]),
          ),
        ]),
        const SizedBox(height: EdSpace.xl),
        Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppTextField(label: s.displayName, controller: _name, maxLength: 60, validator: v.displayName, textInputAction: TextInputAction.next),
            const SizedBox(height: EdSpace.lg),
            AppTextField(
              label: s.username,
              controller: _username,
              hint: s.usernameRules,
              maxLength: 24,
              textDirection: TextDirection.ltr,
              validator: (x) => _usernameRule.hasMatch((x ?? '').trim().toLowerCase()) ? null : s.usernameRules,
              errorText: _usernameError,
              onChanged: (_) => setState(() => _usernameError = null),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: EdSpace.lg),
            AppTextField(label: s.aboutYou, controller: _bio, placeholder: s.aboutYouHint, maxLines: 5, minLines: 3, maxLength: _maxBio),
          ]),
        ),
        const SizedBox(height: EdSpace.sm),
        EdRow(
          leading: AppIcon(AppIcons.pin, size: 18, color: ed.c.ink),
          title: '${wilaya.code} · ${context.loc(wilaya.name)}',
          subtitle: s.yourWilaya,
          chevron: true,
          divider: false,
          onTap: () async {
            final id = await showWilayaSheet(context, selectedId: _wilayaId);
            if (id != null && mounted) setState(() => _wilayaId = id);
          },
        ),
        if (_error != null) _FormError(_error!),
      ],
    );
  }
}

/// A new password. The backend checks the current one and signs the other
/// phones out.
class EdChangePasswordScreen extends StatefulWidget {
  const EdChangePasswordScreen({super.key});

  @override
  State<EdChangePasswordScreen> createState() => _EdChangePasswordScreenState();
}

class _EdChangePasswordScreenState extends State<EdChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  String? _currentError;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final s = context.stringsNow;
    final session = _session(context);
    setState(() => _currentError = _error = null);
    final changed = await session.changePassword(_current.text, _next.text);
    if (!mounted) return;
    if (changed) {
      AppToast.show(context, s.passwordChanged);
      return context.pop();
    }
    final error = session.lastError;
    setState(() => error?.code == 'wrong_password' ? _currentError = s.wrongPassword : _error = error == null ? null : s.apiError(error));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final v = Validators(s);
    final session = context.watch<SessionController>() as LiveSessionController;
    final busy = session.busy;
    final hasPassword = session.me?.hasPassword ?? true;
    return EdPage(
      headline: hasPassword ? s.changePassword : s.setPassword,
      body: hasPassword ? null : s.setPasswordBody,
      children: [
        Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (hasPassword) PasswordField(
              label: s.currentPassword,
              controller: _current,
              validator: v.required,
              errorText: _currentError,
              onChanged: (_) => setState(() => _currentError = null),
            ),
            if (hasPassword) const SizedBox(height: EdSpace.lg),
            PasswordField(label: s.newPassword, controller: _next, validator: v.password, onSubmitted: (_) => _save()),
          ]),
        ),
        if (_error != null) _FormError(_error!),
        EdActions(children: [EdButton(label: busy ? s.saving : (hasPassword ? s.changePassword : s.setPassword), expand: true, onPressed: busy ? null : _save)]),
      ],
    );
  }
}

/// Closes the account, after the password.
class EdDeleteAccountScreen extends StatefulWidget {
  const EdDeleteAccountScreen({super.key});

  @override
  State<EdDeleteAccountScreen> createState() => _EdDeleteAccountScreenState();
}

class _EdDeleteAccountScreenState extends State<EdDeleteAccountScreen> {
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final s = context.stringsNow;
    final session = _session(context);
    if (_password.text.isEmpty && (session.me?.hasPassword ?? true)) return setState(() => _error = s.errRequired);
    final closed = await session.deleteAccount(_password.text);
    if (!mounted) return;
    if (closed) {
      AppToast.show(context, s.accountClosed, icon: AppIcons.trash);
      return context.go(Routes.welcome);
    }
    final error = session.lastError;
    if (error != null) setState(() => _error = s.apiError(error));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final session = context.watch<SessionController>() as LiveSessionController;
    final busy = session.busy;
    final hasPassword = session.me?.hasPassword ?? true;
    return EdPage(
      headline: s.deleteAccountQ,
      body: hasPassword ? s.deleteAccountLive : '${s.deleteAccountLive} ${s.deleteWithGoogleBody}',
      children: [
        if (!hasPassword && _error != null) _FormError(_error!),
        if (hasPassword) PasswordField(
          label: s.enterPasswordToDelete,
          controller: _password,
          errorText: _error,
          onChanged: (_) => setState(() => _error = null),
        ),
        EdActions(children: [
          EdButton(label: busy ? s.loadingLabel : s.deleteAccount, icon: AppIcons.trash, expand: true, onPressed: busy ? null : _delete),
          EdButton(label: s.cancel, style: EdButtonStyle.ghost, expand: true, onPressed: busy ? null : () => context.pop()),
        ]),
      ],
    );
  }
}

class _FormError extends StatelessWidget {
  const _FormError(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: EdSpace.md),
        child: Semantics(liveRegion: true, child: Text(message, style: context.ed.t.small.copyWith(color: context.ed.c.error))),
      );
}
