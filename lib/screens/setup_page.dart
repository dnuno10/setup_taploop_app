import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/setup_models.dart';
import '../services/setup_repository.dart';
import '../services/token_parser.dart';
import '../theme.dart';
import '../widgets/app_shell.dart';
import '../widgets/file_upload_box.dart';
import '../widgets/step_indicator.dart';
import '../widgets/tap_card.dart';

class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  late final SetupRepository repo;
  final Map<String, ProfileDraft> drafts = {};
  final Map<String, GlobalKey<FormState>> formKeys = {};
  final GlobalKey<FormState> sharedFormKey = GlobalKey<FormState>();

  String? token;
  SetupOrder? order;
  bool loading = true;
  bool saving = false;
  String? error;
  int step = 0;

  String companyName = '';
  String? logoUrl;
  String brandPrimaryColor = '#FF5A3D';
  bool useSameProfileForAllCards = false;
  int selectedCardIndex = 0;

  List<String> get steps => const ['Marca', 'Uso', 'Datos', 'Revisión', 'Listo'];

  @override
  void initState() {
    super.initState();
    repo = SetupRepository(Supabase.instance.client);
    token = parseSetupToken();
    _load();
  }

  Future<void> _load() async {
    if (token == null || token!.isEmpty) {
      setState(() {
        loading = false;
        error = 'Este enlace no contiene un token válido.';
      });
      return;
    }

    try {
      final loaded = await repo.getOrder(token!);
      setState(() {
        order = loaded;
        companyName = loaded.companyName ?? '';
        logoUrl = loaded.companyLogoUrl;
        brandPrimaryColor = loaded.brandPrimaryColor ?? '#FF5A3D';
        for (final card in loaded.cards) {
          drafts[card.profile.id] = ProfileDraft.fromProfile(card.profile, sourceCardId: card.id);
          formKeys[card.profile.id] = GlobalKey<FormState>();
        }
        if (loaded.isSubmitted) step = 4;
        loading = false;
      });
    } catch (e) {
      setState(() {
        loading = false;
        error = _cleanError(e);
      });
    }
  }

  Future<void> _refresh({bool preserveDrafts = false}) async {
    if (token == null) return;
    final loaded = await repo.getOrder(token!);
    setState(() {
      order = loaded;
      companyName = loaded.companyName ?? companyName;
      logoUrl = loaded.companyLogoUrl ?? logoUrl;
      brandPrimaryColor = loaded.brandPrimaryColor ?? brandPrimaryColor;
      for (final card in loaded.cards) {
        if (!preserveDrafts || !drafts.containsKey(card.profile.id)) {
          drafts[card.profile.id] = ProfileDraft.fromProfile(card.profile, sourceCardId: card.id);
        }
        formKeys[card.profile.id] ??= GlobalKey<FormState>();
      }
    });
  }

  Future<void> _saveCompany({bool moveNext = true}) async {
    if (token == null) return;
    setState(() => saving = true);
    try {
      await repo.saveCompany(
        setupToken: token!,
        companyName: companyName.trim().isEmpty ? null : companyName.trim(),
        logoUrl: logoUrl,
        brandPrimaryColor: brandPrimaryColor.trim().isEmpty ? '#FF5A3D' : brandPrimaryColor.trim(),
      );
      await _refresh(preserveDrafts: true);
      if (moveNext) _goToStep(1);
      _snack('Guardado.');
    } catch (e) {
      _snack('No se pudo guardar. ${_cleanError(e)}', danger: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _uploadLogo(PickedAsset asset) async {
    if (token == null) return;
    setState(() => saving = true);
    try {
      final url = await repo.uploadLogo(setupToken: token!, bytes: asset.bytes, fileName: asset.name);
      setState(() => logoUrl = url);
      await repo.saveCompany(
        setupToken: token!,
        companyName: companyName.trim().isEmpty ? null : companyName.trim(),
        logoUrl: url,
        brandPrimaryColor: brandPrimaryColor,
      );
      _snack('Logo cargado.');
    } catch (e) {
      _snack('No se pudo subir el logo. ${_cleanError(e)}', danger: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _uploadPhoto(SetupCard card, PickedAsset asset) async {
    if (token == null) return;
    setState(() => saving = true);
    try {
      final url = await repo.uploadProfilePhoto(
        setupToken: token!,
        profileId: card.profile.id,
        bytes: asset.bytes,
        fileName: asset.name,
      );
      setState(() {
        drafts[card.profile.id]?.profilePhotoUrl = url;
        if (useSameProfileForAllCards) {
          for (final c in order!.cards) {
            drafts[c.profile.id]?.profilePhotoUrl = url;
          }
        }
      });
      _snack('Foto cargada.');
    } catch (e) {
      _snack('No se pudo subir la foto. ${_cleanError(e)}', danger: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _saveProfile(SetupCard card, {bool moveNext = false}) async {
    if (token == null) return;
    final draft = drafts[card.profile.id];
    if (draft == null) return;

    final key = useSameProfileForAllCards ? sharedFormKey : formKeys[card.profile.id];
    if (key?.currentState?.validate() == false) return;
    key?.currentState?.save();

    setState(() => saving = true);
    try {
      if (useSameProfileForAllCards) {
        await _saveSharedDraft(draft);
      } else {
        await repo.saveProfile(
          setupToken: token!,
          profileId: draft.profileId,
          payload: draft.toPayload(logoUrl: logoUrl, primaryColor: brandPrimaryColor),
        );
      }
      await _refresh(preserveDrafts: true);
      _snack('Perfil guardado.');
      if (moveNext) {
        if (useSameProfileForAllCards) {
          _goToStep(3);
        } else {
          final next = selectedCardIndex + 1;
          if (next < (order?.cards.length ?? 0)) {
            setState(() => selectedCardIndex = next);
          } else {
            _goToStep(3);
          }
        }
      }
    } catch (e) {
      _snack('No se pudo guardar el perfil. ${_cleanError(e)}', danger: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _saveSharedDraft(ProfileDraft sourceDraft) async {
    for (final card in order!.cards) {
      final target = drafts[card.profile.id];
      if (target == null) continue;
      if (target.profileId != sourceDraft.profileId) target.copyValuesFrom(sourceDraft);
      await repo.saveProfile(
        setupToken: token!,
        profileId: target.profileId,
        payload: target.toPayload(logoUrl: logoUrl, primaryColor: brandPrimaryColor),
      );
    }
  }

  Future<void> _submit() async {
    if (order == null || token == null) return;
    final missing = _missingProfiles();
    if (missing.isNotEmpty) {
      _snack('Falta el nombre en ${missing.length} perfil(es).', danger: true);
      setState(() {
        step = 2;
        selectedCardIndex = order!.cards.indexWhere((c) => c.profile.id == missing.first.profile.id).clamp(0, order!.cards.length - 1);
      });
      return;
    }

    final confirmed = await _confirmSubmitDialog();
    if (confirmed != true) return;

    setState(() => saving = true);
    try {
      for (final card in order!.cards) {
        final draft = drafts[card.profile.id]!;
        await repo.saveProfile(
          setupToken: token!,
          profileId: draft.profileId,
          payload: draft.toPayload(logoUrl: logoUrl, primaryColor: brandPrimaryColor),
        );
      }
      await repo.submitOrder(token!);
      await _refresh();
      _goToStep(4);
      _snack('Datos enviados a producción.');
    } catch (e) {
      _snack('No se pudo enviar a producción. ${_cleanError(e)}', danger: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  List<SetupCard> _missingProfiles() => (order?.cards ?? []).where((c) => drafts[c.profile.id]?.hasRequiredName != true).toList();

  Future<bool?> _confirmSubmitDialog() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: TapLoopColors.brand.withOpacity(.16),
      builder: (context) => Dialog(
        elevation: 0,
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: TapLoopColors.line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.check_circle_outline_rounded, color: TapLoopColors.brand, size: 40),
                const SizedBox(height: 14),
                Text('¿Iniciar producción?', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text('Revisaremos tus datos y prepararemos tus tarjetas.', style: Theme.of(context).textTheme.bodyLarge),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Editar'))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: TapLoopColors.brand),
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text('Confirmar'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _goToStep(int value) => setState(() => step = value.clamp(0, 4));

  void _snack(String message, {bool danger = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: danger ? TapLoopColors.danger : TapLoopColors.ink),
    );
  }

  String _cleanError(Object e) {
    var text = e.toString();
    text = text.replaceFirst('Exception: ', '');
    text = text.replaceFirst('StorageException(message: ', '');
    text = text.replaceFirst('PostgrestException(message: ', '');
    return text;
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      child: loading
          ? const Center(child: CircularProgressIndicator(color: TapLoopColors.brand))
          : error != null
              ? _ErrorState(message: error!)
              : _content(context),
    );
  }

  Widget _content(BuildContext context) {
    final o = order!;
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 820;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 18 : 32, vertical: isMobile ? 24 : 38),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _hero(o),
              const SizedBox(height: 26),
              StepIndicator(currentStep: step, steps: steps, onStepTap: (i) => _goToStep(i)),
              const SizedBox(height: 24),
              if (o.isSubmitted) _SubmittedBanner(order: o),
              if (!o.isSubmitted) ...[
                if (step == 0) _brandStep(),
                if (step == 1) _usageStep(),
                if (step == 2) _profilesStep(isMobile),
                if (step == 3) _reviewStep(),
                if (step == 4) _doneStep(),
              ] else
                _doneStep(),
              const SizedBox(height: 24),
              _supportLine(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero(SetupOrder o) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Configura tus tarjetas', style: Theme.of(context).textTheme.headlineLarge),
              const SizedBox(height: 10),
              Text('Orden ${o.orderNumber}. Completa logo y datos para iniciar producción.', style: Theme.of(context).textTheme.bodyLarge),
            ],
          ),
        ),
        const SizedBox(width: 18),
        _statusChip('${_completedDrafts()}/${o.cards.length} listos'),
      ],
    );
  }

  Widget _statusChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: TapLoopColors.softOrange,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: TapLoopColors.brand.withOpacity(.22)),
      ),
      child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.brand, fontWeight: FontWeight.w900)),
    );
  }

  int _completedDrafts() => drafts.values.where((d) => d.hasRequiredName).length;

  Widget _brandStep() {
    return _plainSection(
      title: 'Marca',
      subtitle: 'Sube el logo y nombre de tu empresa.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            initialValue: companyName,
            decoration: const InputDecoration(labelText: 'Empresa o marca'),
            onChanged: (v) => companyName = v,
          ),
          const SizedBox(height: 16),
          FileUploadBox(
            title: 'Logo principal',
            description: 'PNG, JPG, WEBP o SVG. Máximo 5 MB.',
            currentUrl: logoUrl,
            onPicked: _uploadLogo,
          ),
          const SizedBox(height: 16),
          TextFormField(
            initialValue: brandPrimaryColor,
            decoration: const InputDecoration(labelText: 'Color principal', hintText: '#FF5A3D'),
            onChanged: (v) => brandPrimaryColor = v,
          ),
          const SizedBox(height: 24),
          _footerNav(showBack: false, primaryText: 'Continuar', onPrimary: saving ? null : _saveCompany, secondaryText: 'Guardar', onSecondary: saving ? null : () => _saveCompany(moveNext: false)),
        ],
      ),
    );
  }

  Widget _usageStep() {
    final isMobile = MediaQuery.of(context).size.width < 760;
    return _plainSection(
      title: 'Uso de perfiles',
      subtitle: 'Elige cómo capturar los datos.',
      child: Column(
        children: [
          isMobile
              ? Column(children: [_usageOption(true), const SizedBox(height: 12), _usageOption(false)])
              : Row(children: [Expanded(child: _usageOption(true)), const SizedBox(width: 14), Expanded(child: _usageOption(false))]),
          const SizedBox(height: 22),
          _simpleOrderSummary(),
          const SizedBox(height: 24),
          _footerNav(primaryText: 'Continuar', onPrimary: () => _goToStep(2), onBack: () => _goToStep(0)),
        ],
      ),
    );
  }

  Widget _usageOption(bool sameForAll) {
    final selected = useSameProfileForAllCards == sameForAll;
    return InkWell(
      onTap: () => setState(() => useSameProfileForAllCards = sameForAll),
      borderRadius: BorderRadius.circular(18),
      child: TapCard(
        selected: selected,
        child: Row(
          children: [
            Icon(selected ? Icons.check_circle : (sameForAll ? Icons.copy_all_rounded : Icons.badge_outlined), color: selected ? TapLoopColors.brand : TapLoopColors.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(sameForAll ? 'Mismo perfil' : 'Perfil por tarjeta', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(sameForAll ? 'Una persona, varias tarjetas.' : 'Equipo o datos distintos.', style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _simpleOrderSummary() {
    final o = order!;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        _typePill('PVC NFC', o.pvcCount, Icons.credit_card_rounded),
        _typePill('Metálicas NFC', o.metalCount, Icons.workspace_premium_rounded),
      ],
    );
  }

  Widget _typePill(String label, int count, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: TapLoopColors.soft, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: TapLoopColors.brand),
          const SizedBox(width: 8),
          Text('$label: $count', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.text, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _profilesStep(bool isMobile) {
    final cards = order!.cards;
    final selected = cards[selectedCardIndex.clamp(0, cards.length - 1)];

    if (useSameProfileForAllCards) {
      return _plainSection(
        title: 'Perfil único',
        subtitle: 'Se aplicará a todas tus tarjetas.',
        child: _profileForm(selected, shared: true),
      );
    }

    final selector = _cardList(cards);
    final form = _profileForm(selected);

    return _plainSection(
      title: 'Datos por tarjeta',
      subtitle: 'Selecciona una tarjeta y captura su perfil.',
      child: isMobile
          ? Column(children: [selector, const SizedBox(height: 18), form])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 310, child: selector), const SizedBox(width: 22), Expanded(child: form)]),
    );
  }

  Widget _cardList(List<SetupCard> cards) {
    return Column(
      children: [
        for (var i = 0; i < cards.length; i++) _cardSelector(cards[i], i),
      ],
    );
  }

  Widget _cardSelector(SetupCard card, int index) {
    final d = drafts[card.profile.id];
    final complete = d?.hasRequiredName == true;
    final selected = index == selectedCardIndex;
    final displayName = d?.displayName.isNotEmpty == true ? d!.displayName : 'Tarjeta ${index + 1}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => setState(() => selectedCardIndex = index),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? TapLoopColors.softOrange : TapLoopColors.soft,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? TapLoopColors.brand.withOpacity(.35) : Colors.transparent),
          ),
          child: Row(
            children: [
              Icon(complete ? Icons.check_circle : Icons.circle_outlined, color: complete ? TapLoopColors.success : TapLoopColors.muted, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(displayName, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w900, color: TapLoopColors.text)),
                    const SizedBox(height: 4),
                    _cardTypeBadge(card),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardTypeBadge(SetupCard card) {
    return Text(
      card.isMetal ? 'Metálica NFC' : 'PVC NFC',
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 12,
            color: card.isMetal ? TapLoopColors.ink : TapLoopColors.brand,
            fontWeight: FontWeight.w900,
          ),
    );
  }

  Widget _profileForm(SetupCard card, {bool shared = false}) {
    final draft = drafts[card.profile.id]!;
    final key = shared ? sharedFormKey : formKeys[card.profile.id]!;

    return Form(
      key: key,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!shared) ...[
            Row(
              children: [
                Expanded(child: Text(card.isMetal ? 'Tarjeta metálica NFC' : 'Tarjeta PVC NFC', style: Theme.of(context).textTheme.titleLarge)),
                _StatusPill(complete: draft.hasRequiredName),
              ],
            ),
            const SizedBox(height: 16),
          ],
          FileUploadBox(
            compact: true,
            avatar: true,
            title: 'Foto de perfil',
            description: 'Opcional. Máximo 5 MB.',
            currentUrl: draft.profilePhotoUrl,
            onPicked: (asset) => _uploadPhoto(card, asset),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(builder: (context, constraints) {
            final two = constraints.maxWidth > 720;
            final fieldWidth = two ? (constraints.maxWidth - 14) / 2 : constraints.maxWidth;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _field('Nombre *', draft.firstName, (v) => draft.firstName = v, required: true, width: fieldWidth),
                _field('Apellido', draft.lastName, (v) => draft.lastName = v, width: fieldWidth),
                _field('Puesto', draft.position, (v) => draft.position = v, width: fieldWidth),
                _field('Empresa', draft.company.isEmpty ? companyName : draft.company, (v) => draft.company = v, width: fieldWidth),
                _field('Correo', draft.email, (v) => draft.email = v, width: fieldWidth),
                _field('WhatsApp', draft.phone, (v) => draft.phone = v, width: fieldWidth),
                _field('Sitio web', draft.website, (v) => draft.website = v, width: fieldWidth),
                _field('LinkedIn', draft.linkedinUrl, (v) => draft.linkedinUrl = v, width: fieldWidth),
                _field('Instagram', draft.instagramUrl, (v) => draft.instagramUrl = v, width: fieldWidth),
                _field('Notas', draft.notes, (v) => draft.notes = v, width: constraints.maxWidth, maxLines: 3),
              ],
            );
          }),
          const SizedBox(height: 24),
          _footerNav(
            primaryText: shared ? 'Guardar y revisar' : 'Guardar y continuar',
            onPrimary: saving ? null : () => _saveProfile(card, moveNext: true),
            secondaryText: 'Guardar',
            onSecondary: saving ? null : () => _saveProfile(card),
            onBack: () => _goToStep(1),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, String initial, ValueChanged<String> onChanged, {bool required = false, double? width, int maxLines = 1}) {
    return SizedBox(
      width: width,
      child: TextFormField(
        initialValue: initial,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label),
        validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'El nombre es obligatorio.' : null : null,
        onChanged: onChanged,
        onSaved: (v) => onChanged(v ?? ''),
      ),
    );
  }

  Widget _reviewStep() {
    final cards = order!.cards;
    final missing = _missingProfiles();
    return _plainSection(
      title: 'Revisión',
      subtitle: 'Confirma que cada tarjeta tenga los datos correctos.',
      child: Column(
        children: [
          for (var i = 0; i < cards.length; i++) _reviewRow(cards[i], i),
          if (missing.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Faltan ${missing.length} perfil(es) con nombre.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.danger, fontWeight: FontWeight.w900)),
            ),
          ],
          const SizedBox(height: 24),
          _footerNav(primaryText: 'Enviar a producción', primaryIcon: Icons.send_rounded, primaryOrange: true, onPrimary: saving ? null : _submit, onBack: () => _goToStep(2)),
        ],
      ),
    );
  }

  Widget _reviewRow(SetupCard card, int index) {
    final d = drafts[card.profile.id];
    final name = d?.displayName ?? '';
    final ok = d?.hasRequiredName == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: TapLoopColors.soft, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(ok ? Icons.check_circle : Icons.error_outline, color: ok ? TapLoopColors.success : TapLoopColors.danger, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(name.isEmpty ? 'Tarjeta ${index + 1} sin nombre' : name, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.text, fontWeight: FontWeight.w900))),
          _cardTypeBadge(card),
        ],
      ),
    );
  }

  Widget _doneStep() {
    return _plainSection(
      title: 'Listo',
      subtitle: 'Recibimos tus datos para iniciar producción.',
      child: const Icon(Icons.check_circle, color: TapLoopColors.success, size: 44),
    );
  }

  Widget _plainSection({required String title, required String subtitle, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(subtitle, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 24),
        child,
      ],
    );
  }

  Widget _footerNav({
    required String primaryText,
    required VoidCallback? onPrimary,
    VoidCallback? onBack,
    String? secondaryText,
    VoidCallback? onSecondary,
    IconData primaryIcon = Icons.arrow_forward_rounded,
    bool showBack = true,
    bool primaryOrange = false,
  }) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (showBack) OutlinedButton.icon(onPressed: saving ? null : onBack, icon: const Icon(Icons.arrow_back_rounded), label: const Text('Regresar')),
        if (secondaryText != null) OutlinedButton(onPressed: saving ? null : onSecondary, child: Text(secondaryText)),
        ElevatedButton.icon(
          style: primaryOrange ? ElevatedButton.styleFrom(backgroundColor: TapLoopColors.brand, foregroundColor: Colors.white) : null,
          onPressed: onPrimary,
          icon: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Icon(primaryIcon),
          label: Text(primaryText),
        ),
      ],
    );
  }

  Widget _supportLine() {
    return Center(
      child: SelectableText(
        '¿Necesitas ayuda? hola@taploop.com.mx',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.muted, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.complete});
  final bool complete;

  @override
  Widget build(BuildContext context) {
    return Text(
      complete ? 'Listo' : 'Pendiente',
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: complete ? TapLoopColors.success : TapLoopColors.muted, fontWeight: FontWeight.w900),
    );
  }
}

class _SubmittedBanner extends StatelessWidget {
  const _SubmittedBanner({required this.order});
  final SetupOrder order;

  @override
  Widget build(BuildContext context) {
    return TapCard(
      highlight: true,
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: TapLoopColors.success),
          const SizedBox(width: 12),
          Expanded(child: Text('Esta orden ya fue enviada a producción.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.text, fontWeight: FontWeight.w900))),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: TapCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.link_off_rounded, size: 42, color: TapLoopColors.danger),
                const SizedBox(height: 14),
                Text('No pudimos abrir esta configuración', style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(message, style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                SelectableText('hola@taploop.com.mx', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w900, color: TapLoopColors.brand)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
