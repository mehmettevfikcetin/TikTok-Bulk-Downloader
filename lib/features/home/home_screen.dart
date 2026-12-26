import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/download_progress_event.dart';
import '../../core/models/tiktok_video.dart';
import '../../core/services/backend.dart';
import '../../core/services/cookie_service.dart';
import '../../core/services/desktop.dart';
import '../../core/services/device_service.dart';
import '../../core/services/download_queue_service.dart';
import '../../core/services/error_messages.dart';
import '../../core/services/preferences.dart';
import '../../core/services/python_service.dart';
import '../../core/services/settings_store.dart';
import '../../core/services/shared_link.dart';
import '../../core/services/update_service.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_icon.dart';
import '../common/app_update.dart';
import '../common/empty_state.dart';
import '../common/folder.dart';
import '../common/messages.dart';
import '../common/notice_banner.dart';
import '../cookie/cookie_status_widget.dart';
import '../cookie/log_in.dart';
import '../onboarding/onboarding_screen.dart';
import '../settings/settings_screen.dart';
import 'widgets/error_sheet.dart';
import 'widgets/fetch_progress.dart';
import 'widgets/queue_panel.dart';
import 'widgets/url_input_section.dart';
import 'widgets/video_tile.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.cookieService});

  final CookieService cookieService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _kGoOn = 'go_on_after_update';

  final PythonService _python = PythonService();
  late final DownloadQueueService _queue = DownloadQueueService(_python);
  final TextEditingController _urlController = TextEditingController();

  late final StreamSubscription<QueueEnd> _ends;
  late final AppLifecycleListener _lifecycle;

  /// What the user has copied somewhere else, and may want to fetch.
  String? _copiedLink;

  /// How many videos are in the folder of the old program, when this one has
  /// just taken it over.
  int? _oldVideos;

  bool _fetching = false;
  CookieStatus _cookieStatus = CookieStatus.missing;
  int? _cookieAgeDays;
  bool _hasFetched = false;
  bool _showSingleVideoNotice = false;

  @override
  void initState() {
    super.initState();
    _queue.addListener(_onQueueChanged);
    _ends = _queue.ends.listen(_onQueueEnd);
    _lifecycle = AppLifecycleListener(onResume: _lookAtClipboard);
    HardwareKeyboard.instance.addHandler(_onKey);
    appUpdates.addListener(_onUpdate);
    unawaited(_refreshCookieStatus());
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    await _lookAtClipboard();
    try {
      final found = await PreferencesController().prepareFolder();
      if (mounted) setState(() => _oldVideos = found);
    } on BackendException catch (e) {
      // A list that goes on by itself after the window was opened again.
      debugPrint('the folder stays as it is: $e');
    }
    await _queue.reload();
    if (settings.read(_kGoOn) != null) {
      settings.delete(_kGoOn);
      if (mounted && _queue.canResume) await _download(_queue.resume);
    }
  }

  /// An update closes the app. What it interrupts goes on by itself afterwards.
  void _onUpdate() {
    if (appUpdates.stage == UpdateStage.installing && _queue.isActive) {
      settings.write(_kGoOn, '1');
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    HardwareKeyboard.instance.removeHandler(_onKey);
    appUpdates.removeListener(_onUpdate);
    _ends.cancel();
    _queue.removeListener(_onQueueChanged);
    _queue.dispose();
    _urlController.dispose();
    super.dispose();
  }

  /// What can be done without the mouse, wherever the focus is. Only not while
  /// the user types: there the keys mean what they always do.
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        !HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isAltPressed ||
        !(ModalRoute.isCurrentOf(context) ?? false) ||
        primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() !=
            null) {
      return false;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.keyV when _canFetch:
        _paste();
      case LogicalKeyboardKey.keyA when _queue.canSelect:
        _selectAll();
      case LogicalKeyboardKey.keyP when _queue.isActive && !_queue.isStopping:
        _queue.pause();
      case LogicalKeyboardKey.keyP when _queue.canResume:
        _download(_queue.resume);
      case LogicalKeyboardKey.keyO:
        _openDownloads();
      default:
        return false;
    }
    return true;
  }

  void _onQueueChanged() {
    unawaited(
      showWork(_queue.isActive ? (_queue.progress * 100).floor() : null),
    );
    if (mounted) setState(() {});
  }

  void _onQueueEnd(QueueEnd end) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final saved = _queue.completedCount + _queue.skippedCount;
    final result = _queue.errorCount == 0
        ? l10n.notifyDoneText(saved)
        : l10n.notifyFailedText(saved, _queue.errorCount);
    switch (end) {
      case QueueEnd.done:
        playCue(Cue.done);
        notify(l10n.notifyDone, result);
      case QueueEnd.failed:
        playCue(Cue.problem);
        final reason = _queue.stopError;
        notify(
          l10n.notifyStopped,
          reason == null ? result : describeError(l10n, reason).message,
        );
      case QueueEnd.paused || QueueEnd.cancelled:
        // The user did that, and knows.
        break;
    }
  }

  Future<void> _refreshCookieStatus() async {
    final CookieStatus status;
    try {
      status = await widget.cookieService.getStatus();
    } on BackendException catch (e) {
      debugPrint('the login is not known: $e');
      return;
    }
    if (!mounted) return;
    setState(() {
      _cookieStatus = status;
      _cookieAgeDays = widget.cookieService.cookieAgeDays;
    });
  }

  bool get _canFetch => !_fetching && _queue.isLoaded && !_queue.isActive;

  /// The user comes from a browser, perhaps with a link. Asking for it is one
  /// click; fetching it without a question would be a surprise.
  Future<void> _lookAtClipboard() async {
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final link = findLink(clipboard?.text ?? '');
    setState(() {
      _copiedLink = link != null &&
              isVideoLink(link) &&
              link != _lastLink &&
              link != _urlController.text
          ? link
          : null;
    });
  }

  /// The last one that was fetched, or that the user did not want.
  String? _lastLink;

  Future<void> _fetchCopied() async {
    _urlController.text = _copiedLink!;
    await _fetchLinks();
  }

  Future<void> _paste() async {
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final link = findLink(clipboard?.text ?? '');
    if (link == null) {
      _showError(AppLocalizations.of(context).clipboardHasNoLink);
      return;
    }
    _urlController.text = link;
    setState(() => _copiedLink = null);
    if (_canFetch) await _fetchLinks();
  }

  Future<void> _fetchLinks() async {
    FocusScope.of(context).unfocus();
    final l10n = AppLocalizations.of(context);
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      _showError(l10n.pasteLinkFirst);
      return;
    }
    final link = findLink(url);
    if (link == null) {
      _showError(l10n.notALink);
      return;
    }
    _urlController.text = link;
    _lastLink = link;
    // Whatever it says is about the last try.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() {
      _fetching = true;
      _copiedLink = _oldVideos = null;
      _hasFetched = false;
      _showSingleVideoNotice = false;
    });
    try {
      final videos = await _python.fetchLinks(link);
      if (!mounted) return;
      _queue.show(videos);
      if (videos.isNotEmpty) playCue(Cue.found);
      setState(() {
        _hasFetched = true;
        _showSingleVideoNotice = isTikTokLink(link) &&
            videos.length == 1 &&
            videos.first.isSingleVideo;
      });
    } catch (e) {
      if (!mounted) return;
      // Every failure here — invalid/incomplete URL, private content, network
      // errors — is surfaced as a clean red banner, never a raw exception.
      final error = _describe(e, link);
      _showError(error.message, offerLogin: error.loginMayHelp);
    } finally {
      if (mounted) {
        setState(() {
          _fetching = false;
        });
      }
    }
  }

  /// Begins downloading with one of the ways that the queue has.
  Future<void> _download(Future<void> Function() begin) async {
    try {
      await begin();
      unawaited(playCue(Cue.start));
    } catch (e) {
      if (!mounted) return;
      _showError(AppLocalizations.of(context).failedToStartDownloads(e.toString()));
    }
  }

  Future<void> _cancelDownloads() async {
    try {
      await _queue.cancel();
    } catch (e) {
      if (!mounted) return;
      _showError(AppLocalizations.of(context).cancelFailed(e.toString()));
    }
  }

  Future<void> _clearList() async {
    try {
      await _queue.clear();
    } catch (e) {
      if (!mounted) return;
      _showError(AppLocalizations.of(context).clearListFailed(e.toString()));
      return;
    }
    if (!mounted) return;
    unawaited(playCue(Cue.deselect));
    _urlController.clear();
    setState(() {
      _hasFetched = false;
      _showSingleVideoNotice = false;
    });
  }

  void _toggle(TikTokVideo video) {
    _queue.toggle(video.id);
    playCue(_queue.isSelected(video.id) ? Cue.select : Cue.deselect);
  }

  void _selectAll() {
    final all = _queue.selectedCount < _queue.videos.length;
    _queue.selectAll(all);
    playCue(all ? Cue.select : Cue.deselect);
  }

  Future<void> _openVideo(TikTokVideo video) async {
    if (await openVideo(video.id) || !mounted) return;
    _showError(AppLocalizations.of(context).fileNotFound);
  }

  Future<void> _openDownloads() => showFolder(context);

  Future<void> _showCookieActions() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final l10n = AppLocalizations.of(sheetCtx);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: CookieStatusWidget(
                  status: _cookieStatus,
                  ageDays: _cookieAgeDays,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.login),
                title: Text(l10n.logIn),
                subtitle: Text(l10n.logInSub),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _logIn();
                },
              ),
              ListTile(
                leading: const Icon(Icons.file_open_outlined),
                title: Text(l10n.reimportCookieTitle),
                subtitle: Text(l10n.reimportCookieSubtitle),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _reimportCookie();
                },
              ),
              ListTile(
                leading: const Icon(Icons.tune),
                title: Text(l10n.openSettingsAction),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _openSettings();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _logIn() async {
    if (await logIn(context, widget.cookieService)) await _refreshCookieStatus();
  }

  Future<void> _reimportCookie() async {
    try {
      final ok = await widget.cookieService.importCookieFile();
      if (ok) await _refreshCookieStatus();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showMessage(context, ok ? l10n.cookiesImported : l10n.noFileSelected);
    } catch (e) {
      if (!mounted) return;
      _showError(AppLocalizations.of(context).reimportFailed(e.toString()));
    }
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          cookieService: widget.cookieService,
          python: _python,
          onCookieCleared: _onCookieCleared,
        ),
      ),
    );
    // Returning to home: refresh status in case cookie was re-imported.
    await _refreshCookieStatus();
  }

  Future<void> _onCookieCleared() async {
    // Paused and not cancelled: it can go on with the next cookies.
    if (_queue.isActive) {
      try {
        await _queue.pause();
      } catch (_) {}
    }
    if (!mounted) return;
    final navigator = Navigator.of(context);
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => OnboardingScreen(
          cookieService: widget.cookieService,
          onCompleted: () {
            navigator.pushAndRemoveUntil(
              MaterialPageRoute<void>(
                builder: (_) =>
                    HomeScreen(cookieService: widget.cookieService),
              ),
              (_) => false,
            );
          },
        ),
      ),
      (_) => false,
    );
  }

  AppError _describe(Object error, String link) =>
      describeError(AppLocalizations.of(context), error.toString(), link: link);

  void _showError(String message, {bool offerLogin = false}) => showProblem(
        context,
        message,
        actionLabel: AppLocalizations.of(context).logInShort,
        onAction: offerLogin ? _logIn : null,
      );

  /// Whether there is room for the videos beside the rest: on a tablet, and on
  /// a phone lying on its side, which has no height to give away.
  static bool _isWide(Size size) =>
      size.width >= 840 || (size.width >= 600 && size.width > size.height);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wide = _isWide(MediaQuery.sizeOf(context));
    final hasPanel = _queue.videos.isNotEmpty && !_fetching;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const AppIcon(size: 30),
            const SizedBox(width: 10),
            Flexible(
              child: Text(l10n.appTitle, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          CookieStatusWidget(
            status: _cookieStatus,
            ageDays: _cookieAgeDays,
            onTap: _showCookieActions,
            compact: true,
          ),
          IconButton(
            tooltip: l10n.settingsTooltip,
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: wide ? _buildWide(hasPanel) : _buildNarrow(),
      ),
      // Below the body, so that messages appear above it.
      bottomNavigationBar: hasPanel && !wide ? _buildBottomBar() : null,
    );
  }

  Widget _buildNarrow() {
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverToBoxAdapter(child: _buildTop()),
        ),
        ..._buildVideos(
          width: MediaQuery.sizeOf(context).width,
          maxTileWidth: 150,
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.background,
        border: Border(top: BorderSide(color: context.colors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              QueueStatus(queue: _queue, onClear: _clearList),
              const SizedBox(height: 12),
              _buildActions(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWide(bool hasPanel) {
    final size = MediaQuery.sizeOf(context);
    final paneWidth = size.width < 1100 ? 300.0 : 360.0;
    // In a low window the large ring would push what is below it out of sight.
    final high = size.height >= 680;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: paneWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildTop(),
                      if (hasPanel) ...[
                        const SizedBox(height: 8),
                        QueueStatus(
                          queue: _queue,
                          large: high,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (hasPanel)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: _buildActions(stacked: high, onClear: _clearList),
                ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: CustomScrollView(
            slivers: _buildVideos(
              width: size.width - paneWidth,
              maxTileWidth: 190,
            ),
          ),
        ),
      ],
    );
  }

  /// The link, and what there is to say about its list.
  Widget _buildTop() {
    final l10n = AppLocalizations.of(context);
    final stopError = _queue.stopError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        UrlInputSection(
          controller: _urlController,
          canFetch: _canFetch,
          enabled: !_fetching && !_queue.isActive,
          onFetch: _fetchLinks,
          onPaste: _paste,
        ),
        const SizedBox(height: 4),
        const FolderButton(),
        const SizedBox(height: 6),
        UpdateBanner(),
        if (_copiedLink != null && _canFetch)
          NoticeBanner(
            icon: Icons.link_rounded,
            message: l10n.clipboardLink,
            details: _copiedLink!.replaceFirst(RegExp(r'^https?://(www\.)?'), ''),
            action: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton(
                  onPressed: _fetchCopied,
                  child: Text(l10n.clipboardFetch),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: () => setState(() {
                    _lastLink = _copiedLink;
                    _copiedLink = null;
                  }),
                ),
              ],
            ),
          ),
        if ((_oldVideos ?? 0) > 0)
          NoticeBanner(
            icon: Icons.folder_open_rounded,
            message: l10n.oldFolderFound(
              appPreferences.value.folder,
              _oldVideos!,
            ),
            action: IconButton(
              icon: const Icon(Icons.close_rounded, size: 20),
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => setState(() => _oldVideos = null),
            ),
          ),
        if (_showSingleVideoNotice)
          NoticeBanner(
            message: l10n.singleVideoNotice,
            action: IconButton(
              icon: const Icon(Icons.close_rounded, size: 20),
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => setState(() => _showSingleVideoNotice = false),
            ),
          ),
        if (stopError != null &&
            _queue.videos.isNotEmpty &&
            !_queue.isActive &&
            !_fetching)
          NoticeBanner(
            message: l10n.queueStopped(
              describeError(l10n, stopError, link: _queue.videos.first.url)
                  .message,
            ),
          ),
      ],
    );
  }

  Widget _buildActions({bool stacked = false, VoidCallback? onClear}) =>
      QueueActions(
        queue: _queue,
        stacked: stacked,
        onStart: () => _download(_queue.start),
        onResume: () => _download(_queue.resume),
        onRetryFailed: () => _download(_queue.retryFailed),
        onPause: _queue.pause,
        onCancel: _cancelDownloads,
        onOpenDownloads: _openDownloads,
        onClear: onClear,
      );

  /// The videos, or what there is instead, in an area of [width].
  List<Widget> _buildVideos({
    required double width,
    required double maxTileWidth,
  }) {
    final videos = _queue.videos;
    if (_fetching || !_queue.isLoaded) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _fetching
              ? FetchProgress(stream: _python.linkProgressStream)
              : null,
        ),
      ];
    }
    if (videos.isEmpty) {
      return [
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: max(28, (width - 380) / 2)),
          sliver:
              SliverFillRemaining(hasScrollBody: false, child: _buildEmpty()),
        ),
      ];
    }
    return [
      if (_queue.canSelect) PinnedHeaderSliver(child: _buildSelectAll()),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        sliver: SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: maxTileWidth,
            childAspectRatio: kCoverRatio,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
          ),
          itemCount: videos.length,
          itemBuilder: (context, i) => _buildTile(videos[i]),
        ),
      ),
    ];
  }

  Widget _buildTile(TikTokVideo video) {
    final event = _queue.eventFor(video.id);
    return VideoTile(
      key: ValueKey(video.id),
      video: video,
      event: event,
      included: _queue.isIncluded(video.id),
      begun: _queue.isActive || _queue.canResume,
      onToggle: _queue.canSelect ? () => _toggle(video) : null,
      onTap: switch (event?.status) {
        DownloadStatus.completed ||
        DownloadStatus.skipped =>
          () => _openVideo(video),
        DownloadStatus.error => () => showErrorSheet(
              context,
              video: video,
              error: event?.error,
              onRetry: () => _download(() => _queue.retry(video)),
              onLogIn: _logIn,
            ),
        _ => null,
      },
    );
  }

  Widget _buildEmpty() {
    final l10n = AppLocalizations.of(context);
    if (_hasFetched) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: l10n.noVideosFoundTitle,
        body: l10n.noVideosFoundBody,
      );
    }
    return EmptyState(
      icon: Icons.arrow_downward_rounded,
      title: l10n.noVideosYetTitle,
      body: l10n.noVideosYetBody,
      actions: [
        if (_cookieStatus == CookieStatus.missing)
          OutlinedButton.icon(
            onPressed: _logIn,
            icon: const Icon(Icons.login_rounded, size: 20),
            label: Text(l10n.logIn),
          ),
      ],
    );
  }

  Widget _buildSelectAll() {
    final l10n = AppLocalizations.of(context);
    final selected = _queue.selectedCount;
    final total = _queue.videos.length;
    return Material(
      color: context.colors.background,
      child: InkWell(
        onTap: _selectAll,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 16, 0),
          child: Row(
            children: [
              Checkbox(
                tristate: true,
                value:
                    selected == total ? true : (selected == 0 ? false : null),
                onChanged: (_) => _selectAll(),
              ),
              Expanded(
                child: Text(
                  l10n.selectAll,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.selectedOfTotal(selected, total),
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: context.colors.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
