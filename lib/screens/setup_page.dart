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

  final Map<String, ProfileDraft> drafts = {};
  final Map<String, GlobalKey<FormState>> formKeys = {};
  final GlobalKey<FormState> sharedFormKey = GlobalKey<FormState>();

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
        error = 'Este enlace no contiene un token de configuración válido.';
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
        drafts.clear();
        formKeys.clear();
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
      if (selectedCardIndex >= loaded.cards.length) selectedCardIndex = 0;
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
      _snack('Datos de marca guardados.');
      if (moveNext) _goToStep(1);
    } catch (e) {
      _snack('No se pudo guardar la marca. ${_cleanError(e)}', danger: true);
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
      _snack('Logo cargado correctamente.');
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
      _snack('Foto cargada. Recuerda guardar el perfil.');
    } catch (e) {
      _snack('No se pudo subir la foto. ${_cleanError(e)}', danger: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _saveProfile(SetupCard card, {bool moveNext = false, bool quiet = false}) async {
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
      if (!quiet) _snack(useSameProfileForAllCards ? 'Perfil aplicado a todas las tarjetas.' : 'Perfil guardado.');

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
      _snack('Falta agregar el nombre en ${missing.length} perfil(es).', danger: true);
      setState(() {
        step = 2;
        final idx = order!.cards.indexWhere((c) => c.profile.id == missing.first.profile.id);
        selectedCardIndex = idx < 0 ? 0 : idx;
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

  List<SetupCard> _missingProfiles() {
    return (order?.cards ?? []).where((c) => drafts[c.profile.id]?.hasRequiredName != true).toList();
  }

  Future<bool?> _confirmSubmitDialog() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: TapLoopColors.brand.withOpacity(.18),
      builder: (context) {
        return Dialog(
          elevation: 0,
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: TapLoopColors.softOrange,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: TapLoopColors.brand.withOpacity(.28)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: TapLoopColors.brand.withOpacity(.14), borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.send_rounded, color: TapLoopColors.brand),
                  ),
                  const SizedBox(height: 16),
                  Text('¿Confirmas tus tarjetas para iniciar producción?', style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 10),
                  Text(
                    'Al confirmar, enviaremos tus datos al equipo de TapLoop para comenzar diseño y producción. Revisa que cada tarjeta PVC o metálica tenga los datos correctos.',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Seguir editando'))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: TapLoopColors.brand, foregroundColor: Colors.white),
                          onPressed: () => Navigator.of(context).pop(true),
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          label: const Text('Confirmar producción'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _goToStep(int value) {
    if (!mounted) return;
    setState(() => step = value.clamp(0, steps.length - 1));
  }

  void _snack(String message, {bool danger = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: danger ? TapLoopColors.danger : TapLoopColors.ink,
      ),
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
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 28, vertical: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _hero(o, isMobile),
              const SizedBox(height: 22),
              StepIndicator(currentStep: step, steps: steps, onStepTap: (i) => _goToStep(i)),
              const SizedBox(height: 22),
              _helpBox(),
              const SizedBox(height: 22),
              if (o.isSubmitted) _SubmittedBanner(order: o),
              if (!o.isSubmitted) ...[
                if (step == 0) _brandStep(),
                if (step == 1) _usageStep(),
                if (step == 2) _profilesStep(isMobile),
                if (step == 3) _reviewStep(),
                if (step == 4) _doneStep(),
              ] else
                _doneStep(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero(SetupOrder o, bool isMobile) {
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Configura tus tarjetas TapLoop', style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 10),
        Text(
          'Sube tu logo y llena los datos de cada perfil. Solo el nombre es obligatorio. Separaremos tus tarjetas PVC y metálicas para que no se mezclen los datos.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ],
    );

    final stats = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: TapLoopColors.soft, borderRadius: BorderRadius.circular(18), border: Border.all(color: TapLoopColors.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _miniStat('Orden', o.orderNumber),
          const SizedBox(height: 10),
          _miniStat('Tarjetas', '${o.cards.length}'),
          const SizedBox(height: 10),
          _miniStat('PVC', '${o.pvcCount}'),
          const SizedBox(height: 10),
          _miniStat('Metálicas', '${o.metalCount}'),
          const SizedBox(height: 10),
          _miniStat('Perfiles listos', '${_completedDrafts()}/${o.cards.length}'),
          if (o.customerEmail != null) ...[
            const SizedBox(height: 10),
            _miniStat('Cliente', o.customerEmail!),
          ],
        ],
      ),
    );

    return TapCard(
      padding: EdgeInsets.all(isMobile ? 22 : 30),
      child: isMobile
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [copy, const SizedBox(height: 22), stats])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: copy), const SizedBox(width: 24), stats]),
    );
  }

  int _completedDrafts() => drafts.values.where((d) => d.hasRequiredName).length;

  Widget _miniStat(String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$label: ', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800)),
        Flexible(child: Text(value, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.text, fontWeight: FontWeight.w900))),
      ],
    );
  }

  Widget _helpBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: TapLoopColors.softOrange, borderRadius: BorderRadius.circular(18), border: Border.all(color: TapLoopColors.brand.withOpacity(.18))),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Icon(Icons.support_agent_rounded, color: TapLoopColors.brand, size: 20),
          Text('¿Quieres atención personalizada?', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.text, fontWeight: FontWeight.w900)),
          SelectableText('Escríbenos a hola@taploop.com.mx', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.brand, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _brandStep() {
    return TapCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepHeader('1. Datos generales de marca', 'Carga el logo y los datos base que nos servirán para diseñar tus tarjetas.'),
          const SizedBox(height: 22),
          TextFormField(
            initialValue: companyName,
            decoration: const InputDecoration(labelText: 'Empresa o marca', hintText: 'Ej. TapLoop México'),
            onChanged: (v) => companyName = v,
          ),
          const SizedBox(height: 16),
          FileUploadBox(
            title: 'Logo principal',
            description: 'Se guardará en la cubeta setup-logo y quedará relacionado con esta orden.',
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
          _footerNav(
            showBack: false,
            primaryText: 'Continuar',
            onPrimary: saving ? null : _saveCompany,
            secondaryText: 'Guardar avance',
            onSecondary: saving ? null : () => _saveCompany(moveNext: false),
          ),
        ],
      ),
    );
  }

  Widget _usageStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepHeader('2. ¿Cómo quieres configurar tus perfiles?', 'Puedes usar los mismos datos en todas las tarjetas o capturar un perfil distinto por tarjeta.'),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 780;
          final option1 = _usageOption(
            selected: useSameProfileForAllCards,
            icon: Icons.copy_all_rounded,
            title: 'Usar el mismo perfil en todas las tarjetas',
            body: 'Ideal si compraste varias tarjetas para la misma persona. Capturas una vez y se aplica a todas.',
            onTap: () => setState(() => useSameProfileForAllCards = true),
          );
          final option2 = _usageOption(
            selected: !useSameProfileForAllCards,
            icon: Icons.badge_outlined,
            title: 'Un perfil por tarjeta',
            body: 'Ideal para equipos. Cada tarjeta conserva sus datos, y distinguimos si es PVC o metálica.',
            onTap: () => setState(() => useSameProfileForAllCards = false),
          );
          return isMobile ? Column(children: [option1, const SizedBox(height: 14), option2]) : Row(children: [Expanded(child: option1), const SizedBox(width: 16), Expanded(child: option2)]);
        }),
        const SizedBox(height: 18),
        _cardTypeSummary(),
        const SizedBox(height: 24),
        _footerNav(primaryText: 'Continuar a datos', onPrimary: saving ? null : () => _goToStep(2), onBack: () => _goToStep(0)),
      ],
    );
  }

  Widget _usageOption({required bool selected, required IconData icon, required String title, required String body, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: TapCard(
        selected: selected,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(selected ? Icons.check_circle : icon, color: selected ? TapLoopColors.brand : TapLoopColors.ink),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(body, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardTypeSummary() {
    final o = order!;
    return TapCard(
      highlight: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tarjetas detectadas en tu orden', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          Text('Cada registro queda relacionado a esta orden y conserva si es PVC o metálica.', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _typePill('PVC NFC', o.pvcCount, Icons.credit_card_rounded),
              _typePill('Metálicas NFC', o.metalCount, Icons.workspace_premium_rounded),
            ],
          ),
        ],
      ),
    );
  }

  Widget _typePill(String label, int count, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: TapLoopColors.line)),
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
    if (cards.isEmpty) return _ErrorState(message: 'Esta orden no tiene tarjetas relacionadas.');
    final selected = cards[selectedCardIndex.clamp(0, cards.length - 1)];

    if (useSameProfileForAllCards) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_sameProfileNotice(), const SizedBox(height: 18), _profileForm(selected, shared: true)]);
    }

    final list = TapCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Selecciona una tarjeta', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text('No mezcles datos: cada tarjeta conserva si es PVC o metálica.', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 14),
          for (var i = 0; i < cards.length; i++) _cardSelector(cards[i], i),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: saving ? null : () => _goToStep(3), icon: const Icon(Icons.fact_check_outlined), label: const Text('Revisar todo')),
        ],
      ),
    );

    if (isMobile) return Column(children: [list, const SizedBox(height: 18), _profileForm(selected)]);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 350, child: list), const SizedBox(width: 18), Expanded(child: _profileForm(selected))]);
  }

  Widget _sameProfileNotice() {
    return TapCard(
      highlight: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.copy_all_rounded, color: TapLoopColors.brand),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Estás usando el mismo perfil en todas las tarjetas. Los datos que captures aquí se copiarán a cada registro de la orden, manteniendo la identificación de PVC o metálica en cada tarjeta.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.text, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardSelector(SetupCard card, int index) {
    final d = drafts[card.profile.id];
    final complete = d?.hasRequiredName == true || card.profile.status == 'completed';
    final selected = index == selectedCardIndex;
    final displayName = d?.displayName.isNotEmpty == true ? d!.displayName : 'Perfil ${index + 1}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => setState(() => selectedCardIndex = index),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? TapLoopColors.softOrange : TapLoopColors.soft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? TapLoopColors.ink : TapLoopColors.line),
          ),
          child: Row(
            children: [
              Icon(complete ? Icons.check_circle : Icons.radio_button_unchecked, color: complete ? TapLoopColors.success : TapLoopColors.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(displayName, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w900, color: TapLoopColors.text)),
                    const SizedBox(height: 3),
                    _cardTypeBadge(card),
                  ],
                ),
              ),
              if (selected) const Icon(Icons.chevron_right_rounded, color: TapLoopColors.ink),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardTypeBadge(SetupCard card) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: card.isMetal ? TapLoopColors.metal : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: card.isMetal ? TapLoopColors.metal : TapLoopColors.line),
      ),
      child: Text(
        card.shortTypeLabel,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12, color: card.isMetal ? Colors.white : TapLoopColors.text, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _profileForm(SetupCard card, {bool shared = false}) {
    final draft = drafts[card.profile.id]!;
    final key = shared ? sharedFormKey : formKeys[card.profile.id]!;

    return TapCard(
      child: Form(
        key: key,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(shared ? 'Datos del perfil único' : card.label(selectedCardIndex), style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      Text(shared ? 'Estos datos se aplicarán a todas las tarjetas de la orden.' : card.typeDescription, style: Theme.of(context).textTheme.bodyMedium),
                      if (!shared) ...[const SizedBox(height: 10), _cardTypeBadge(card)],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _StatusPill(complete: draft.hasRequiredName),
              ],
            ),
            const SizedBox(height: 20),
            FileUploadBox(
              compact: true,
              avatar: true,
              title: 'Foto de perfil',
              description: 'Se guardará en setup-profile y quedará relacionada a este perfil.',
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
                  _field('Teléfono / WhatsApp', draft.phone, (v) => draft.phone = v, width: fieldWidth),
                  _field('Sitio web', draft.website, (v) => draft.website = v, width: fieldWidth),
                  _field('LinkedIn', draft.linkedinUrl, (v) => draft.linkedinUrl = v, width: fieldWidth),
                  _field('Instagram', draft.instagramUrl, (v) => draft.instagramUrl = v, width: fieldWidth),
                  _field('Facebook', draft.facebookUrl, (v) => draft.facebookUrl = v, width: fieldWidth),
                  _field('X / Twitter', draft.twitterUrl, (v) => draft.twitterUrl = v, width: fieldWidth),
                  _field('Dirección', draft.address, (v) => draft.address = v, width: constraints.maxWidth, maxLines: 2),
                  _field('Notas de diseño o comentarios', draft.notes, (v) => draft.notes = v, width: constraints.maxWidth, maxLines: 3),
                ],
              );
            }),
            const SizedBox(height: 24),
            _footerNav(
              primaryText: shared ? 'Guardar y revisar' : 'Guardar y continuar',
              onPrimary: saving ? null : () => _saveProfile(card, moveNext: true),
              secondaryText: 'Guardar perfil',
              onSecondary: saving ? null : () => _saveProfile(card),
              onBack: () => _goToStep(1),
            ),
          ],
        ),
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
    return TapCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepHeader('Revisa antes de enviar', 'Cuando envíes a producción, recibiremos tus datos para diseñar y preparar tus tarjetas.'),
          const SizedBox(height: 22),
          for (var i = 0; i < cards.length; i++) _reviewRow(cards[i], i),
          const SizedBox(height: 20),
          if (missing.isNotEmpty)
            Text('Faltan ${missing.length} perfil(es) con nombre obligatorio.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.danger, fontWeight: FontWeight.w900)),
          const SizedBox(height: 20),
          _footerNav(
            primaryText: 'Enviar a producción',
            primaryIcon: Icons.send_rounded,
            primaryOrange: true,
            onPrimary: saving ? null : _submit,
            onBack: () => _goToStep(2),
          ),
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: TapLoopColors.soft, borderRadius: BorderRadius.circular(16), border: Border.all(color: TapLoopColors.line)),
      child: Row(
        children: [
          Icon(ok ? Icons.check_circle : Icons.error_outline, color: ok ? TapLoopColors.success : TapLoopColors.danger),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name.isEmpty ? 'Perfil ${index + 1} sin nombre' : name, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w900, color: TapLoopColors.text)),
                const SizedBox(height: 4),
                _cardTypeBadge(card),
              ],
            ),
          ),
          Text(card.cardNumber.isEmpty ? '#${index + 1}' : card.cardNumber, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }

  Widget _doneStep() {
    return TapCard(
      selected: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle, color: TapLoopColors.success, size: 42),
          const SizedBox(height: 14),
          Text('Datos enviados a producción', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text('Recibimos la información de tus tarjetas. Nuestro equipo revisará los datos y continuará con el diseño/producción.', style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }

  Widget _stepHeader(String title, String subtitle) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 8), Text(subtitle, style: Theme.of(context).textTheme.bodyMedium)]);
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
      spacing: 12,
      runSpacing: 12,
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
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.complete});
  final bool complete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: complete ? const Color(0xFFF0FDF4) : TapLoopColors.soft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: complete ? const Color(0xFFBBF7D0) : TapLoopColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(complete ? Icons.check_circle : Icons.edit_outlined, size: 15, color: complete ? TapLoopColors.success : TapLoopColors.muted),
          const SizedBox(width: 6),
          Text(complete ? 'Listo' : 'Borrador', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}

class _SubmittedBanner extends StatelessWidget {
  const _SubmittedBanner({required this.order});
  final SetupOrder order;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: const Color(0xFFF0FDF4), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFBBF7D0))),
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: TapLoopColors.success),
            const SizedBox(width: 12),
            Expanded(child: Text('Esta orden ya fue enviada a producción.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.text, fontWeight: FontWeight.w900))),
          ],
        ),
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
                const Icon(Icons.link_off_rounded, size: 46, color: TapLoopColors.danger),
                const SizedBox(height: 16),
                Text('No pudimos abrir esta configuración', style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
                const SizedBox(height: 10),
                Text(message, style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                SelectableText('Soporte: hola@taploop.com.mx', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w900, color: TapLoopColors.brand)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
