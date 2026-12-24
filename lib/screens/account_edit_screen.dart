import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/account_model.dart';
import '../models/bucket_config.dart';
import '../providers/account_provider.dart';
import '../providers/locale_provider.dart';
import '../services/oss_service.dart';
import '../widgets/common_widgets.dart';

class AccountEditScreen extends StatefulWidget {
  final String? accountId;
  const AccountEditScreen({super.key, this.accountId});

  @override
  State<AccountEditScreen> createState() => _AccountEditScreenState();
}

class _AccountEditScreenState extends State<AccountEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _akIdCtrl = TextEditingController();
  final _akSecretCtrl = TextEditingController();
  bool _secretVisible = false;
  bool _isSaving = false;

  // 存储桶配置列表（可多个）
  final List<_BucketFormData> _buckets = [];

  AccountModel? _existingAccount;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadExisting());
  }

  void _loadExisting() {
    if (!mounted || widget.accountId == null) return;
    final provider = context.read<AccountProvider>();
    final account = provider.getAccountById(widget.accountId!);
    if (account == null) return;
    _existingAccount = account;
    _nameCtrl.text = account.name;
    _akIdCtrl.text = account.accessKeyId;
    _akSecretCtrl.text = account.accessKeySecret;

    final buckets = provider.getBucketConfigsByAccount(account.id);
    setState(() {
      _buckets.addAll(buckets.map((b) => _BucketFormData.fromModel(b)));
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _akIdCtrl.dispose();
    _akSecretCtrl.dispose();
    for (final bucket in _buckets) {
      bucket.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final provider = context.read<AccountProvider>();

    try {
      if (_existingAccount == null) {
        // 新增账户
        final account = provider.createNewAccount(
          name: _nameCtrl.text.trim(),
          accessKeyId: _akIdCtrl.text.trim(),
          accessKeySecret: _akSecretCtrl.text.trim(),
        );
        await provider.addAccount(account);

        // 保存存储桶配置
        for (final b in _buckets) {
          if (b.isValid) {
            final config = provider.createNewBucketConfig(
              accountId: account.id,
              name: b.nameCtrl.text.trim(),
              bucketName: b.bucketNameCtrl.text.trim(),
              endpoint: b.selectedEndpoint,
              region: b.selectedRegion,
            );
            await provider.addBucketConfig(config);
          }
        }
      } else {
        // 更新账户
        final updated = _existingAccount!.copyWith(
          name: _nameCtrl.text.trim(),
          accessKeyId: _akIdCtrl.text.trim(),
          accessKeySecret: _akSecretCtrl.text.trim(),
        );
        await provider.updateAccount(updated);

        // 更新存储桶配置
        final existingBuckets =
            provider.getBucketConfigsByAccount(_existingAccount!.id);
        final existingIds = existingBuckets.map((b) => b.id).toSet();
        final newIds = _buckets
            .where((b) => b.existingId != null)
            .map((b) => b.existingId!)
            .toSet();

        // 删除移除的存储桶
        for (final id in existingIds.difference(newIds)) {
          await provider.deleteBucketConfig(id);
        }

        // 更新或新增
        for (final b in _buckets) {
          if (!b.isValid) continue;
          if (b.existingId != null) {
            final config = provider.getBucketConfigById(b.existingId!);
            if (config != null) {
              await provider.updateBucketConfig(config.copyWith(
                name: b.nameCtrl.text.trim(),
                bucketName: b.bucketNameCtrl.text.trim(),
                endpoint: b.selectedEndpoint,
                region: b.selectedRegion,
              ));
            }
          } else {
            final config = provider.createNewBucketConfig(
              accountId: _existingAccount!.id,
              name: b.nameCtrl.text.trim(),
              bucketName: b.bucketNameCtrl.text.trim(),
              endpoint: b.selectedEndpoint,
              region: b.selectedRegion,
            );
            await provider.addBucketConfig(config);
          }
        }
      }

      if (mounted && ModalRoute.of(context)!.isCurrent) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${context.read<LocaleProvider>().t('保存失败', 'Save failed')}: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _testConnection(int bucketIndex) async {
    final b = _buckets[bucketIndex];
    if (_akIdCtrl.text.isEmpty || _akSecretCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.read<LocaleProvider>().t('请先填写 AccessKey 信息', 'Please fill in AccessKey info first'))),
      );
      return;
    }
    if (!b.isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.read<LocaleProvider>().t('请先填写完整的存储桶信息', 'Please fill in complete bucket info'))),
      );
      return;
    }

    setState(() => b.isTesting = true);
    try {
      final tempAccount = AccountModel(
        id: 'test',
        name: 'test',
        accessKeyId: _akIdCtrl.text.trim(),
        accessKeySecret: _akSecretCtrl.text.trim(),
        createdAt: DateTime.now(),
      );
      final tempBucket = BucketConfig(
        id: 'test',
        accountId: 'test',
        name: 'test',
        bucketName: b.bucketNameCtrl.text.trim(),
        endpoint: b.selectedEndpoint,
        region: b.selectedRegion,
        createdAt: DateTime.now(),
      );
      final oss = OssService(account: tempAccount, bucket: tempBucket);
      final ok = await oss.testConnection();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? context.read<LocaleProvider>().t('连接成功！', 'Connection successful!') : context.read<LocaleProvider>().t('连接失败，请检查配置', 'Connection failed, check config')),
            backgroundColor: ok ? Colors.green : Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('${context.read<LocaleProvider>().t('连接测试失败', 'Connection test failed')}: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => b.isTesting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.accountId != null;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: context.read<LocaleProvider>().t(isEdit ? '编辑账户' : '新增账户', isEdit ? 'Edit Account' : 'New Account'),
            actions: [
              TextButton(
                onPressed: _isSaving ? null : () => Navigator.pop(context),
                child: Text(context.read<LocaleProvider>().t('取消', 'Cancel')),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(context.read<LocaleProvider>().t('保存', 'Save')),
              ),
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 账户基本信息
                    _SectionTitle(title: context.read<LocaleProvider>().t('账户信息', 'Account Info')),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            TextFormField(
                              controller: _nameCtrl,
                              decoration: InputDecoration(
                                labelText: context.read<LocaleProvider>().t('账户名称', 'Account Name'),
                                hintText: context.read<LocaleProvider>().t('如：我的阿里云账户', 'e.g., My Aliyun Account'),
                                prefixIcon: const Icon(Icons.label_outline),
                              ),
                              validator: (v) =>
                                  v == null || v.trim().isEmpty ? context.read<LocaleProvider>().t('请输入账户名称', 'Please enter account name') : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _akIdCtrl,
                              decoration: InputDecoration(
                                labelText: 'AccessKey ID',
                                hintText: context.read<LocaleProvider>().t('阿里云 AccessKey ID', 'Aliyun AccessKey ID'),
                                prefixIcon: const Icon(Icons.key_outlined),
                              ),
                              validator: (v) =>
                                  v == null || v.trim().isEmpty
                                      ? context.read<LocaleProvider>().t('请输入 AccessKey ID', 'Please enter AccessKey ID')
                                      : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _akSecretCtrl,
                              obscureText: !_secretVisible,
                              decoration: InputDecoration(
                                labelText: 'AccessKey Secret',
                                hintText: context.read<LocaleProvider>().t('阿里云 AccessKey Secret', 'Aliyun AccessKey Secret'),
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  icon: Icon(_secretVisible
                                      ? Icons.visibility_off
                                      : Icons.visibility),
                                  onPressed: () => setState(
                                      () => _secretVisible = !_secretVisible),
                                ),
                              ),
                              validator: (v) =>
                                  v == null || v.trim().isEmpty
                                      ? context.read<LocaleProvider>().t('请输入 AccessKey Secret', 'Please enter AccessKey Secret')
                                      : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    // 存储桶配置
                    Row(
                      children: [
                        _SectionTitle(title: context.read<LocaleProvider>().t('存储桶配置', 'Bucket Config')),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () =>
                              setState(() => _buckets.add(_BucketFormData())),
                          icon: const Icon(Icons.add, size: 16),
                          label: Text(context.read<LocaleProvider>().t('添加存储桶', 'Add Bucket')),
                        ),
                      ],
                    ),
                    if (_buckets.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          context.read<LocaleProvider>().t('暂无存储桶配置，点击右上角添加', 'No bucket config, click button to add'),
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ),
                    ..._buckets.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final b = entry.value;
                      return _BucketConfigCard(
                        key: ObjectKey(b),
                        data: b,
                        index: idx,
                        onRemove: () {
                          setState(() => _buckets.removeAt(idx));
                          b.dispose();
                        },
                        onTest: () => _testConnection(idx),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .titleSmall
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _BucketFormData {
  final String? existingId;
  final nameCtrl = TextEditingController();
  final bucketNameCtrl = TextEditingController();
  String selectedRegion = kAliyunRegions.first['region']!;
  final endpointCtrl =
      TextEditingController(text: kAliyunRegions.first['endpoint']);
  String get selectedEndpoint => endpointCtrl.text.trim();

  // OssService adds the scheme and bucket name to this host.
  static final _hostLabel = RegExp(
      r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$', caseSensitive: false);
  bool get hasValidEndpoint =>
      selectedEndpoint.length <= 253 &&
      selectedEndpoint.contains('.') &&
      selectedEndpoint.split('.').every(_hostLabel.hasMatch);
  bool isTesting = false;

  _BucketFormData({this.existingId});

  factory _BucketFormData.fromModel(BucketConfig config) {
    final data = _BucketFormData(existingId: config.id);
    data.nameCtrl.text = config.name;
    data.bucketNameCtrl.text = config.bucketName;
    data.selectedRegion = config.region;
    data.endpointCtrl.text = config.endpoint;
    return data;
  }

  bool get isValid =>
      nameCtrl.text.trim().isNotEmpty &&
      bucketNameCtrl.text.trim().isNotEmpty &&
      hasValidEndpoint;

  void dispose() {
    nameCtrl.dispose();
    bucketNameCtrl.dispose();
    endpointCtrl.dispose();
  }
}

class _BucketConfigCard extends StatefulWidget {
  final _BucketFormData data;
  final int index;
  final VoidCallback onRemove;
  final VoidCallback onTest;

  const _BucketConfigCard({
    super.key,
    required this.data,
    required this.index,
    required this.onRemove,
    required this.onTest,
  });

  @override
  State<_BucketConfigCard> createState() => _BucketConfigCardState();
}

class _BucketConfigCardState extends State<_BucketConfigCard> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = widget.data;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('${context.read<LocaleProvider>().t('存储桶', 'Bucket')} ${widget.index + 1}',
                    style: theme.textTheme.labelLarge),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: widget.onRemove,
                  color: Colors.red,
                  tooltip: context.read<LocaleProvider>().t('删除此存储桶', 'Delete this bucket'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: d.nameCtrl,
              validator: (v) => v == null || v.trim().isEmpty
                  ? context.read<LocaleProvider>().t('请输入配置名称', 'Enter a config name')
                  : null,
              decoration: InputDecoration(
                labelText: context.read<LocaleProvider>().t('配置名称', 'Config Name'),
                hintText: context.read<LocaleProvider>().t('如：生产环境图片桶', 'e.g., Production Image Bucket'),
                prefixIcon: const Icon(Icons.label_outline),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: d.bucketNameCtrl,
              validator: (v) => v == null || v.trim().isEmpty
                  ? context.read<LocaleProvider>().t('请输入 Bucket 名称', 'Enter a bucket name')
                  : null,
              decoration: InputDecoration(
                labelText: context.read<LocaleProvider>().t('Bucket 名称', 'Bucket Name'),
                hintText: context.read<LocaleProvider>().t('如：my-bucket', 'e.g., my-bucket'),
                prefixIcon: const Icon(Icons.storage_outlined),
              ),
            ),
            const SizedBox(height: 12),
            // Region 选择
            DropdownButtonFormField<String>(
              initialValue: d.selectedRegion,
              decoration: InputDecoration(
                labelText: context.read<LocaleProvider>().t('地域 (Region)', 'Region'),
                prefixIcon: const Icon(Icons.location_on_outlined),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              isExpanded: true,
              menuMaxHeight: 300,
              items: kAliyunRegions
                  .map((r) => DropdownMenuItem(
                        value: r['region'],
                        child: Text(r['label']!),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                final region =
                    kAliyunRegions.firstWhere((r) => r['region'] == v);
                setState(() {
                  d.selectedRegion = v;
                  d.endpointCtrl.text = region['endpoint']!;
                });
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: d.endpointCtrl,
              keyboardType: TextInputType.url,
              autocorrect: false,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (_) => d.hasValidEndpoint
                  ? null
                  : context.read<LocaleProvider>().t(
                      '请填写有效域名，不含协议或路径', 'Enter a host without scheme or path'),
              decoration: InputDecoration(
                labelText: 'Endpoint',
                helperText: context.watch<LocaleProvider>().t(
                    '切换地域会重置为默认域名，可手动修改', 'Changing region resets this editable host'),
                prefixIcon: const Icon(Icons.link_outlined),
              ),
            ),
            const SizedBox(height: 12),
            // 测试连接按钮
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: d.isTesting ? null : widget.onTest,
                icon: d.isTesting
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.wifi_tethering, size: 16),
                label: Text(d.isTesting ? context.read<LocaleProvider>().t('测试中...', 'Testing...') : context.read<LocaleProvider>().t('测试连接', 'Test Connection')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
