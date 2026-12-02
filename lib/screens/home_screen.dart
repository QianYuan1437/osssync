import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/sync_task.dart';
import '../providers/account_provider.dart';
import '../providers/locale_provider.dart';
import '../providers/sync_provider.dart';
import '../services/auto_start_service.dart';
import '../services/storage_service.dart';
import '../utils/app_navigator.dart';
import '../widgets/common_widgets.dart';
import '../widgets/choice_menu.dart';
import '../services/window_material.dart';
import '../providers/theme_provider.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onManage});
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncProvider>();
    final accounts = context.watch<AccountProvider>();
    final t = context.watch<LocaleProvider>().t;
    final colors = Theme.of(context).colorScheme;
    final tasks = sync.tasks;
    final enabled = tasks.where((task) => task.isEnabled).length;
    final canSync = enabled > 0 && !sync.hasAnySyncing;
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
          child: PageHeader(title: t('控制台', 'Dashboard'), actions: [
        FilledButton.icon(
            onPressed: canSync ? sync.runAllEnabledTasks : null,
            icon: const Icon(Icons.sync_rounded, size: 18),
            label: Text(sync.hasAnySyncing
                ? t('同步中…', 'Syncing…')
                : t('立即同步全部', 'Sync all'))),
      ])),
      SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverLayoutBuilder(builder: (_, constraints) {
            final columns = constraints.crossAxisExtent >= 720 ? 4 : 2;
            return SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    mainAxisExtent: 82),
                delegate: SliverChildListDelegate([
                  _StatCard(
                      icon: Icons.manage_accounts_outlined,
                      label: t('账户数', 'Accounts'),
                      value: '${accounts.accounts.length}',
                      color: colors.primary),
                  _StatCard(
                      icon: Icons.sync_rounded,
                      label: t('同步任务', 'Tasks'),
                      value: '${tasks.length}',
                      color: colors.secondary),
                  _StatCard(
                      icon: Icons.check_circle_outline,
                      label: t('已启用', 'Enabled'),
                      value: '$enabled',
                      color: colors.tertiary),
                  _StatCard(
                      icon: Icons.error_outline,
                      label: t('错误任务', 'Errors'),
                      value:
                          '${tasks.where((task) => task.status == SyncStatus.error).length}',
                      color: colors.error),
                ]));
          })),
      SliverToBoxAdapter(
          child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: Row(children: [
                Text(t('同步任务状态', 'Task status'),
                    style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                TextButton.icon(
                    onPressed: onManage,
                    icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                    label: Text(t('管理任务', 'Manage tasks'))),
              ]))),
      if (tasks.isEmpty)
        SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Card(
                    child: EmptyState(
                        icon: Icons.cloud_sync_outlined,
                        message: t('暂无同步任务', 'No sync tasks'),
                        action: FilledButton.tonalIcon(
                            icon: const Icon(Icons.add, size: 16),
                            onPressed: () => accounts.accounts.isEmpty
                                ? AppNavigator.toNewAccount(context)
                                : AppNavigator.toNewTask(context),
                            label: Text(accounts.accounts.isEmpty
                                ? t('添加账户', 'Add account')
                                : t('创建同步任务', 'Create task'))))))),
      if (tasks.isNotEmpty)
        SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            sliver: SliverList.builder(
                itemCount: tasks.length,
                itemBuilder: (_, index) {
                  final task = tasks[index];
                  return _TaskStatusCard(
                      task: task,
                      accountName:
                          accounts.getAccountById(task.accountId)?.name ??
                              t('未知账户', 'Unknown account'),
                      bucketName: accounts
                              .getBucketConfigById(task.bucketConfigId)
                              ?.bucketName ??
                          t('未知存储桶', 'Unknown bucket'),
                      progress: sync.getProgress(task.id),
                      onSync: () => sync.runSync(task.id),
                      onEdit: () => AppNavigator.toEditTask(context, task.id));
                })),
    ]);
  }
}

class AppSettingsScreen extends StatelessWidget {
  const AppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(children: [
      PageHeader(
          title: context.watch<LocaleProvider>().t('应用设置', 'App settings')),
      Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Card(
              child: Column(
            children: [
              if (supportsWindowMaterials) ...const [
                _MaterialSetting(),
                Divider(height: 1),
              ],
              const _LanguageSetting(),
              if (defaultTargetPlatform != TargetPlatform.android &&
                  defaultTargetPlatform != TargetPlatform.iOS) ...const [
                Divider(height: 1),
                _CloseActionSetting(),
                Divider(height: 1),
                _StartMinimizedSetting(),
                Divider(height: 1),
                _AutoStartSetting(),
                Divider(height: 1),
                _WindowSizeSetting(),
              ],
            ],
          ))),
    ]);
  }
}

class _MaterialSetting extends StatelessWidget {
  const _MaterialSetting();

  @override
  Widget build(BuildContext context) {
    final t = context.watch<LocaleProvider>().t;
    final theme = context.watch<ThemeProvider>();
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.blur_on_rounded, size: 18),
            const SizedBox(width: 12),
            Expanded(child: Text(t('窗口材质', 'Window material'))),
            ChoiceMenu<WindowMaterial>(
              width: 160,
              label: t('窗口材质', 'Window material'),
              value: theme.material,
              onChanged: theme.setMaterial,
              options: {
                WindowMaterial.solid: t('纯色', 'Solid'),
                WindowMaterial.transparent: t('透明', 'Transparent'),
                WindowMaterial.acrylic: t('亚克力', 'Acrylic'),
                WindowMaterial.mica: t('云母', 'Mica')
              },
            ),
          ]),
          if (theme.materialUnavailable)
            Text(t('当前系统不支持此材质，已使用纯色。',
                'This material is unavailable. Using a solid background.')),
          if (theme.translucent)
            Row(children: [
              Text(t('背景不透明度', 'Background opacity')),
              Expanded(
                  child: Slider(
                      value: theme.opacity,
                      min: .35,
                      max: 1,
                      divisions: 65,
                      onChanged: theme.previewOpacity,
                      onChangeEnd: theme.saveOpacity)),
              Text('${(theme.opacity * 100).round()}%'),
            ]),
        ]));
  }
}

/// 语言设置项
class _LanguageSetting extends StatelessWidget {
  const _LanguageSetting();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localeProvider = context.watch<LocaleProvider>();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.language,
              size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      context.watch<LocaleProvider>().t('语言', 'Language'),
                      style: theme.textTheme.bodyMedium,
                    ),
                    const Spacer(),
                    _LanguageChip(
                      label: '简体中文',
                      value: 'zh',
                      groupValue: localeProvider.locale,
                      onChanged: (value) {
                        if (value != null) localeProvider.setLocale(value);
                      },
                    ),
                    const SizedBox(width: 10),
                    _LanguageChip(
                      label: 'English',
                      value: 'en',
                      groupValue: localeProvider.locale,
                      onChanged: (value) {
                        if (value != null) localeProvider.setLocale(value);
                      },
                    ),
                  ],
                ),
                Text(
                  context.watch<LocaleProvider>().t(
                        '当前：${localeProvider.locale == 'zh' ? '简体中文' : 'English'}',
                        'Current: ${localeProvider.locale == 'zh' ? '简体中文' : 'English'}',
                      ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 语言选择芯片
class _LanguageChip extends StatelessWidget {
  final String label;
  final String value;
  final String groupValue;
  final ValueChanged<String?> onChanged;

  const _LanguageChip({
    required this.label,
    required this.value,
    required this.groupValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSelected = value == groupValue;
    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.12)
              : theme.colorScheme.surfaceContainerHighest,
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
            width: isSelected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurfaceVariant,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

/// 关闭行为设置项
class _CloseActionSetting extends StatefulWidget {
  const _CloseActionSetting();

  @override
  State<_CloseActionSetting> createState() => _CloseActionSettingState();
}

class _CloseActionSettingState extends State<_CloseActionSetting> {
  late String _closeAction;
  late bool _isSet;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  void _loadSettings() {
    final storage = context.read<StorageService>();
    _closeAction = storage.getCloseAction();
    _isSet = storage.isCloseActionSet();
  }

  Future<void> _onActionChanged(String? value) async {
    if (value == null) return;
    final storage = context.read<StorageService>();
    await storage.saveCloseAction(value);
    await storage.setCloseActionConfirmed();
    setState(() {
      _closeAction = value;
      _isSet = true;
    });
  }

  Future<void> _onResetSetting() async {
    final storage = context.read<StorageService>();
    await storage.resetCloseActionSetting();
    setState(() => _isSet = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context
              .read<LocaleProvider>()
              .t('已重置，下次关闭时将重新询问', 'Reset, will ask next time')),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.close,
              size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      context
                          .watch<LocaleProvider>()
                          .t('关闭窗口行为', 'Close Window Behavior'),
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(width: 8),
                    if (!_isSet)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.tertiaryContainer,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          context.watch<LocaleProvider>().t('未设置', 'Not Set'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onTertiaryContainer,
                          ),
                        ),
                      ),
                    const Spacer(),
                    _SettingRadioChip(
                      label: context
                          .watch<LocaleProvider>()
                          .t('最小化到系统托盘', 'Minimize to Tray'),
                      icon: Icons.minimize,
                      value: 'minimize',
                      groupValue: _closeAction,
                      onChanged: _onActionChanged,
                    ),
                    const SizedBox(width: 10),
                    _SettingRadioChip(
                      label:
                          context.watch<LocaleProvider>().t('退出程序', 'Exit App'),
                      icon: Icons.exit_to_app,
                      value: 'exit',
                      groupValue: _closeAction,
                      onChanged: _onActionChanged,
                    ),
                    if (_isSet) ...[
                      const SizedBox(width: 10),
                      TextButton.icon(
                        onPressed: _onResetSetting,
                        icon: const Icon(Icons.refresh, size: 14),
                        label: Text(
                            context.watch<LocaleProvider>().t('重置', 'Reset')),
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.onSurfaceVariant,
                          textStyle: theme.textTheme.bodySmall,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  context.watch<LocaleProvider>().t(
                        _isSet
                            ? '当前：${_closeAction == 'minimize' ? '最小化到系统托盘' : '退出程序'}'
                            : '尚未设置，下次关闭时将询问',
                        _isSet
                            ? 'Current: ${_closeAction == 'minimize' ? 'Minimize to tray' : 'Exit app'}'
                            : 'Not set, will ask next time',
                      ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 启动时最小化设置项
class _StartMinimizedSetting extends StatefulWidget {
  const _StartMinimizedSetting();

  @override
  State<_StartMinimizedSetting> createState() => _StartMinimizedSettingState();
}

class _StartMinimizedSettingState extends State<_StartMinimizedSetting> {
  late bool _startMinimized;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  void _loadSettings() {
    final storage = context.read<StorageService>();
    _startMinimized = storage.getStartMinimized();
  }

  Future<void> _onChanged(bool value) async {
    final storage = context.read<StorageService>();
    await storage.saveStartMinimized(value);
    setState(() => _startMinimized = value);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.read<LocaleProvider>().t(
                value ? '已启用启动时最小化' : '已禁用启动时最小化',
                value ? 'Start minimized enabled' : 'Start minimized disabled',
              )),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.minimize,
              size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context
                      .watch<LocaleProvider>()
                      .t('启动时最小化到托盘', 'Start Minimized to Tray'),
                  style: theme.textTheme.bodyMedium,
                ),
                Text(
                  context.watch<LocaleProvider>().t(
                        '应用启动时自动最小化到系统托盘',
                        'Automatically minimize to system tray on startup',
                      ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _startMinimized,
            onChanged: _onChanged,
          ),
        ],
      ),
    );
  }
}

/// 开机自启设置项
class _AutoStartSetting extends StatefulWidget {
  const _AutoStartSetting();

  @override
  State<_AutoStartSetting> createState() => _AutoStartSettingState();
}

class _AutoStartSettingState extends State<_AutoStartSetting> {
  bool _autoStart = false;
  bool _loading = true;
  final _autoStartService = AutoStartService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSettings();
    });
  }

  Future<void> _loadSettings() async {
    if (!mounted) return;
    final storage = context.read<StorageService>();
    final autoStart = storage.getAutoStart();
    // 验证实际的自启动文件状态
    final isEnabled = await _autoStartService.isAutoStartEnabled();
    // 如果存储的值与实际状态不一致，以实际状态为准
    if (autoStart != isEnabled) {
      await storage.saveAutoStart(isEnabled);
    }
    if (mounted) {
      setState(() {
        _autoStart = isEnabled;
        _loading = false;
      });
    }
  }

  Future<void> _onChanged(bool value) async {
    setState(() => _loading = true);
    try {
      final storage = context.read<StorageService>();
      await _autoStartService.setAutoStart(value);
      await storage.saveAutoStart(value);
      if (mounted) {
        setState(() {
          _autoStart = value;
          _loading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.read<LocaleProvider>().t(
                  value ? '已启用开机自启' : '已禁用开机自启',
                  value ? 'Auto-start enabled' : 'Auto-start disabled',
                )),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.read<LocaleProvider>().t(
                  '设置开机自启失败: $e',
                  'Failed to set auto-start: $e',
                )),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.power_settings_new,
              size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.watch<LocaleProvider>().t('开机自启', 'Auto Start'),
                  style: theme.textTheme.bodyMedium,
                ),
                Text(
                  context.watch<LocaleProvider>().t(
                        '系统启动时自动运行应用',
                        'Automatically run app on system startup',
                      ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          _loading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Switch(
                  value: _autoStart,
                  onChanged: _onChanged,
                ),
        ],
      ),
    );
  }
}

/// 单选样式的 Chip 按钮
class _SettingRadioChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final String value;
  final String groupValue;
  final ValueChanged<String?> onChanged;

  const _SettingRadioChip({
    required this.label,
    required this.icon,
    required this.value,
    required this.groupValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSelected = value == groupValue;
    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.12)
              : theme.colorScheme.surfaceContainerHighest,
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
            width: isSelected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                Text(label,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskStatusCard extends StatelessWidget {
  final SyncTask task;
  final String accountName;
  final String bucketName;
  final String? progress;
  final VoidCallback onSync;
  final VoidCallback onEdit;

  const _TaskStatusCard({
    required this.task,
    required this.accountName,
    required this.bucketName,
    this.progress,
    required this.onSync,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSyncing = task.status == SyncStatus.syncing;
    final isError = task.status == SyncStatus.error;

    Color statusColor;
    IconData statusIcon;
    switch (task.status) {
      case SyncStatus.syncing:
        statusColor = theme.colorScheme.primary;
        statusIcon = Icons.sync;
        break;
      case SyncStatus.success:
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        break;
      case SyncStatus.error:
        statusColor = Colors.red;
        statusIcon = Icons.error;
        break;
      case SyncStatus.idle:
        statusColor = theme.colorScheme.onSurfaceVariant;
        statusIcon = Icons.radio_button_unchecked;
        break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // 状态图标
                isSyncing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: statusColor,
                        ),
                      )
                    : Icon(statusIcon, size: 18, color: statusColor),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(task.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600))),
                const SizedBox(width: 8),
                if (!task.isEnabled)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                        context.watch<LocaleProvider>().t('已禁用', 'Disabled'),
                        style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  onPressed: onEdit,
                  tooltip: context.watch<LocaleProvider>().t('编辑', 'Edit'),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 4),
                FilledButton.tonal(
                  onPressed: isSyncing ? null : onSync,
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                  child: Text(
                      context.watch<LocaleProvider>().t(
                            isSyncing ? '同步中' : '立即同步',
                            isSyncing ? 'Syncing' : 'Sync Now',
                          ),
                      style: const TextStyle(fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // 进度消息
            if (progress != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  progress!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            // 详情信息
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _InfoChip(icon: Icons.folder_outlined, label: task.localPath),
                _InfoChip(
                    icon: Icons.cloud_outlined,
                    label: '$bucketName/${task.remotePath}'),
                _InfoChip(
                    icon: Icons.swap_horiz, label: task.syncDirection.label),
                if (task.intervalMinutes > 0)
                  _InfoChip(
                      icon: Icons.schedule,
                      label: context.watch<LocaleProvider>().t(
                            '每 ${task.intervalMinutes} 分钟',
                            'Every ${task.intervalMinutes} min',
                          )),
                if (task.lastSyncAt != null)
                  _InfoChip(
                      icon: Icons.access_time,
                      label: context.watch<LocaleProvider>().t(
                            '上次: ${DateFormat('MM-dd HH:mm').format(task.lastSyncAt!.toLocal())}',
                            'Last: ${DateFormat('MM-dd HH:mm').format(task.lastSyncAt!.toLocal())}',
                          )),
              ],
            ),
            if (isError && task.lastError != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline,
                        size: 14, color: Colors.red),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        task.lastError!,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: Colors.red),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: Text(
            label,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// 窗口大小设置项
class _WindowSizeSetting extends StatefulWidget {
  const _WindowSizeSetting();

  @override
  State<_WindowSizeSetting> createState() => _WindowSizeSettingState();
}

class _WindowSizeSettingState extends State<_WindowSizeSetting> {
  String? _selectedSize;
  final List<Map<String, dynamic>> _presetSizes = [
    {'label': '800 × 600', 'width': 800, 'height': 600},
    {'label': '1024 × 768', 'width': 1024, 'height': 768},
    {'label': '1280 × 720', 'width': 1280, 'height': 720},
    {'label': '1280 × 800', 'width': 1280, 'height': 800},
    {'label': '1366 × 768', 'width': 1366, 'height': 768},
    {'label': '1440 × 900', 'width': 1440, 'height': 900},
    {'label': '1920 × 1080', 'width': 1920, 'height': 1080},
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSettings();
    });
  }

  void _loadSettings() {
    if (!mounted) return;
    final storage = context.read<StorageService>();
    final width = storage.getWindowWidth();
    final height = storage.getWindowHeight();
    final currentSize = '$width × $height';
    // 如果当前尺寸不在预设中，使用第一个作为默认值
    if (_presetSizes.any((s) => s['label'] == currentSize)) {
      _selectedSize = currentSize;
    } else {
      _selectedSize = _presetSizes.first['label'] as String;
    }
    if (mounted) setState(() {});
  }

  Future<void> _onSizeChanged(String? label) async {
    if (label == null) return;
    final preset = _presetSizes.firstWhere((s) => s['label'] == label);
    final storage = context.read<StorageService>();
    await storage.saveWindowWidth(preset['width'] as int);
    await storage.saveWindowHeight(preset['height'] as int);
    setState(() => _selectedSize = label);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.read<LocaleProvider>().t(
                '窗口大小已更改，重启应用后生效',
                'Window size changed, will take effect after restart',
              )),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = context.watch<LocaleProvider>();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.aspect_ratio,
              size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Text(locale.t('窗口大小', 'Window Size'),
              style: theme.textTheme.bodyMedium),
          const Spacer(),
          ChoiceMenu<String>(
            label: locale.t('窗口大小', 'Window Size'),
            width: 160,
            value: _selectedSize ?? '',
            onChanged: _onSizeChanged,
            options: {
              for (final size in _presetSizes)
                size['label'] as String: size['label'] as String
            },
          ),
        ],
      ),
    );
  }
}
