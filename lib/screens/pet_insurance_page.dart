import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'medical_claim_selector_page.dart';

class PetInsurancePage extends StatefulWidget {
  final String petId;
  const PetInsurancePage({super.key, required this.petId});

  @override
  State<PetInsurancePage> createState() => _PetInsurancePageState();
}

class _PetInsurancePageState extends State<PetInsurancePage> {
  static const green = Color(0xFF2E7D5B);
  static const _products = <Map<String, String>>[
    {
      'company': '富邦產險', 'plan': '毛起來愛 4.0',
      'summary': '提供門診、住院及手術等保障；醫療理賠須留意指定獸醫院及不同方案條件。',
      'tags': '醫療保障,指定獸醫院,多方案',
      'url': 'https://www.fubon.com/insurance/b2c/content/prod_pet/index.html',
    },
    {
      'company': '國泰產險', 'plan': '寵物綜合保險',
      'summary': '有基礎、進階與完整方案；門診保障依方案而異，投保前請核對自負額。',
      'tags': '多方案,門診保障依方案,自負額',
      'url': 'https://www.cathay-ins.com.tw/cathayins/personal/pet/',
    },
    {
      'company': '旺旺友聯產險', 'plan': '寵物全能綜合保險',
      'summary': '官方資訊標示合作通路限定與指定獸醫院；醫療保障與額度請依方案確認。',
      'tags': '醫療保障,指定獸醫院,合作通路',
      'url': 'https://www.wwunion.com/?page_id=25908',
    },
    {
      'company': '和泰產險', 'plan': '寵物綜合保險',
      'summary': '官方商品文件介紹醫療及其他保障；目前承作通路與商品內容請向官方確認。',
      'tags': '官方條款,醫療保障,通路先確認',
      'url': 'https://www.hotains.com.tw/WebImage/Portal/DocumentDownload/20250324_fcdfec6e-91fd-41f2-918d-3d111b836f68/57e23353-d6de-45b5-8486-b87a1df35a8f.pdf',
    },
  ];

  Future<void> _openOfficial(String url) async {
    final target = Uri.parse(url);
    try {
      if (await launchUrl(target, mode: LaunchMode.externalApplication)) return;
      throw StateError('無法開啟瀏覽器');
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: url));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('無法直接開啟官方頁面，連結已複製')));
    }
  }

  Future<void> _edit(Map<String, dynamic> existing) async {
    final company = TextEditingController(text: '${existing['company'] ?? ''}');
    final plan = TextEditingController(text: '${existing['plan'] ?? ''}');
    final number = TextEditingController(text: '${existing['policyNumber'] ?? ''}');
    final note = TextEditingController(text: '${existing['note'] ?? ''}');
    final deductible = TextEditingController(text: '${existing['deductible'] ?? ''}');
    final reimbursement = TextEditingController(text: '${existing['reimbursementRate'] ?? ''}');
    final visitLimit = TextEditingController(text: '${existing['perVisitLimit'] ?? ''}');
    final remainingLimit = TextEditingController(text: '${existing['remainingAnnualLimit'] ?? ''}');
    DateTime? start = DateTime.tryParse('${existing['startDate'] ?? ''}');
    DateTime? expiry = DateTime.tryParse('${existing['expiryDate'] ?? ''}');
    var saving = false;
    try {
      await showDialog<void>(context: context, builder: (dialogContext) =>
        StatefulBuilder(builder: (dialogContext, update) => AlertDialog(
          title: const Text('保單資料'),
          content: SizedBox(width: 440, child: SingleChildScrollView(child:
            Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: company,
                decoration: const InputDecoration(labelText: '保險公司')),
              TextField(controller: plan,
                decoration: const InputDecoration(labelText: '方案名稱')),
              TextField(controller: number,
                inputFormatters: [FilteringTextInputFormatter.allow(
                  RegExp(r'[A-Za-z0-9/ _-]'))],
                decoration: const InputDecoration(labelText: '保單號碼（選填）')),
              ListTile(contentPadding: EdgeInsets.zero,
                title: Text(start == null ? '生效日（試算必填）' :
                  '生效日：${start!.year}/${start!.month}/${start!.day}'),
                trailing: const Icon(Icons.calendar_month),
                onTap: saving ? null : () async {
                  final chosen = await showDatePicker(context: dialogContext,
                    initialDate: start ?? DateTime.now(),
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now().add(const Duration(days: 3650)));
                  if (chosen != null) update(() => start = chosen);
                }),
              ListTile(contentPadding: EdgeInsets.zero,
                title: Text(expiry == null ? '到期日（選填）' :
                  '到期日：${expiry!.year}/${expiry!.month}/${expiry!.day}'),
                trailing: const Icon(Icons.calendar_month),
                onTap: saving ? null : () async {
                  final chosen = await showDatePicker(context: dialogContext,
                    initialDate: expiry ?? DateTime.now(),
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now().add(const Duration(days: 3650)));
                  if (chosen != null) update(() => expiry = chosen);
                }),
              TextField(controller: note, maxLines: 2,
                decoration: const InputDecoration(labelText: '保障備註（選填）')),
              const SizedBox(height: 12),
              const Text('門診理賠試算條款（請照實際保單填寫；不清楚可留空）'),
              TextField(controller: deductible,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: const InputDecoration(labelText: '每次自負額（元）')),
              TextField(controller: reimbursement,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: const InputDecoration(labelText: '可給付比例（0–100%）')),
              TextField(controller: visitLimit,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: const InputDecoration(labelText: '每次給付上限（元）')),
              TextField(controller: remainingLimit,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: const InputDecoration(labelText: '本年度剩餘額度（元）')),
            ]))),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('取消')),
            FilledButton(onPressed: saving ? null : () async {
              if (company.text.trim().isEmpty || plan.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('請填寫保險公司與方案名稱')));
                return;
              }
              final terms = [deductible, reimbursement, visitLimit, remainingLimit];
              final parsed = terms.map((field) => field.text.trim().isEmpty
                  ? null : double.tryParse(field.text.trim())).toList();
              if (terms.asMap().entries.any((entry) =>
                  entry.value.text.trim().isNotEmpty && parsed[entry.key] == null) ||
                  parsed.any((value) => value != null && (!value.isFinite || value < 0)) ||
                  parsed[1] != null && parsed[1]! > 100 ||
                  !RegExp(r'^[A-Za-z0-9/ _-]*$').hasMatch(number.text.trim()) ||
                  start != null && expiry != null && start!.isAfter(expiry!)) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('請檢查數字、比例及保單日期')));
                return;
              }
              update(() => saving = true);
              try {
                final uid = FirebaseAuth.instance.currentUser?.uid;
                if (uid == null) throw StateError('請先登入');
                final ref = FirebaseFirestore.instance.collection('pets').doc(widget.petId);
                await FirebaseFirestore.instance.runTransaction((tx) async {
                  final pet = await tx.get(ref);
                  if (pet.data()?['owner_uid'] != uid) throw StateError('沒有保單修改權限');
                  tx.update(ref, {'insurancePolicy': {
                    'company': company.text.trim(), 'plan': plan.text.trim(),
                    'policyNumber': number.text.trim(),
                    'startDate': start == null ? '' :
                      '${start!.year.toString().padLeft(4, '0')}-${start!.month.toString().padLeft(2, '0')}-${start!.day.toString().padLeft(2, '0')}',
                    'expiryDate': expiry == null ? '' :
                      '${expiry!.year.toString().padLeft(4, '0')}-${expiry!.month.toString().padLeft(2, '0')}-${expiry!.day.toString().padLeft(2, '0')}',
                    'note': note.text.trim(),
                    'deductible': parsed[0],
                    'reimbursementRate': parsed[1],
                    'perVisitLimit': parsed[2],
                    'remainingAnnualLimit': parsed[3],
                  }, 'updatedAt': FieldValue.serverTimestamp()});
                });
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              } catch (error) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('保單儲存失敗：$error')));
                if (dialogContext.mounted) update(() => saving = false);
              }
            }, child: Text(saving ? '儲存中…' : '儲存')),
          ],
        )));
    } finally {
      company.dispose(); plan.dispose(); number.dispose(); note.dispose();
      deductible.dispose(); reimbursement.dispose();
      visitLimit.dispose(); remainingLimit.dispose();
    }
  }

  double? _policyNumber(Map<String, dynamic> policy, String key) {
    final value = policy[key];
    return value is num ? value.toDouble() : double.tryParse('$value');
  }

  DateTime? _recordDate(Map<String, dynamic> record) {
    final value = record['recordDate'] ?? record['visitDate'];
    return value is Timestamp ? value.toDate() : DateTime.tryParse('${value ?? ''}');
  }

  Widget _claimEstimates(Map<String, dynamic> policy) {
    final start = DateTime.tryParse('${policy['startDate'] ?? ''}');
    final end = DateTime.tryParse('${policy['expiryDate'] ?? ''}');
    final deductible = _policyNumber(policy, 'deductible');
    final rate = _policyNumber(policy, 'reimbursementRate');
    final visitLimit = _policyNumber(policy, 'perVisitLimit');
    final remaining = _policyNumber(policy, 'remainingAnnualLimit');
    final termsReady = '${policy['company'] ?? ''}'.trim().isNotEmpty &&
        start != null && end != null && deductible != null && rate != null &&
        visitLimit != null && remaining != null && rate >= 0 && rate <= 100 &&
        deductible >= 0 && visitLimit >= 0 && remaining >= 0;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('health_records')
          .where('petId', isEqualTo: widget.petId).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('看診紀錄暫時無法讀取');
        if (!snapshot.hasData) return const LinearProgressIndicator();
        final visits = snapshot.data!.docs.where((doc) {
          final data = doc.data();
          return data['recordType'] == 'medical' &&
              (data['type'] == '看診' || data['type'] == null);
        }).toList()..sort((a, b) {
          final aDate = _recordDate(a.data());
          final bDate = _recordDate(b.data());
          return (bDate ?? DateTime(1900)).compareTo(aDate ?? DateTime(1900));
        });
        if (visits.isEmpty) return const Card(child: ListTile(
          title: Text('還沒有可試算的看診紀錄'),
          subtitle: Text('先新增實際看診事件與費用，這裡才會出現資料。')));
        return Column(children: [for (final doc in visits) Builder(builder: (_) {
          final data = doc.data();
          final rawCost = data['cost'];
          final cost = rawCost is num ? rawCost.toDouble() : double.tryParse('$rawCost');
          final date = _recordDate(data);
          final dateLabel = date == null ? '日期未填' :
              '${date.year}/${date.month}/${date.day}';
          final proofAttached = '${data['claimProofUrl'] ?? ''}'.isNotEmpty;
          final coveredDate = termsReady && date != null &&
              !DateTime(date.year, date.month, date.day).isBefore(start!) &&
              !DateTime(date.year, date.month, date.day).isAfter(end!);
          final amount = coveredDate && cost != null && cost > 0
              ? math.min(math.min(math.max(cost - deductible!, 0) * rate! / 100,
                  visitLimit!), remaining!).round() : null;
          final status = !termsReady ? '保單試算條款未填齊' :
              date == null ? '看診日期未填' :
              !coveredDate ? '不在保單生效期間' :
              cost == null || cost <= 0 ? '看診費用未填' :
              '條件試算：NT\$ $amount';
          return Card(child: ListTile(
            leading: const Icon(Icons.calculate_outlined, color: green),
            title: Text('${data['title'] ?? '看診紀錄'} · $dateLabel'),
            subtitle: Text('實際費用：${cost == null ? '未填' : 'NT\$ $cost'}'
                '\n$status${proofAttached ? ' · 已附就醫證明' : ' · 請另備就醫證明'}'),
            isThreeLine: true,
          ));
        })]);
      },
    );
  }

  Widget _officialProductCard(Map<String, String> product) => Card(
    margin: const EdgeInsets.all(4),
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          CircleAvatar(backgroundColor: const Color(0xFFE8F2E8),
            child: Text(product['company']!.substring(0, 1),
              style: const TextStyle(color: green, fontWeight: FontWeight.bold))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(product['company']!, style: const TextStyle(
                fontSize: 17, fontWeight: FontWeight.bold)),
              Text(product['plan']!, style: const TextStyle(color: Colors.black54)),
            ])),
          const Icon(Icons.pets_outlined, color: green),
        ]),
        const SizedBox(height: 14),
        Text(product['summary']!),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final tag in product['tags']!.split(','))
            Chip(label: Text(tag, style: const TextStyle(fontSize: 12)),
              visualDensity: VisualDensity.compact),
        ]),
        const Divider(height: 24),
        TextButton.icon(
          onPressed: () => _openOfficial(product['url']!),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: Text('查看${product['company']}官方資訊'),
        ),
      ],
    )),
  );

  Widget _officialProducts() => LayoutBuilder(builder: (context, constraints) {
    final width = constraints.maxWidth;
    final cardWidth = width >= 720 ? (width - 8) / 2 : width;
    return Wrap(children: [
      for (final product in _products)
        SizedBox(width: cardWidth, child: _officialProductCard(product)),
    ]);
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('寵物保險'),
      backgroundColor: green, foregroundColor: Colors.white),
    body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('pets').doc(widget.petId).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text('保單讀取失敗：${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final pet = snapshot.data!.data();
        if (pet == null) return const Center(child: Text('找不到寵物資料'));
        final policy = (pet['insurancePolicy'] as Map?)?.cast<String, dynamic>() ?? {};
        final company = '${policy['company'] ?? ''}'.trim();
        final policyNumber = '${policy['policyNumber'] ?? ''}'.trim();
        final expiry = DateTime.tryParse('${policy['expiryDate'] ?? ''}');
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('我的保單', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(company.isEmpty ? '尚未新增保單' : '$company · ${policy['plan'] ?? ''}'),
              if (company.isNotEmpty) const Text('請依保單或保險公司資料核對，以下資料由飼主自行記錄。'),
              if (company.isNotEmpty) ...[
                Text('保單號碼：${policyNumber.isEmpty ? '未填' : policyNumber}'),
                Text(expiry == null ? '到期日未填' :
                  expiry.isBefore(DateTime.now()) ? '可能已到期' :
                  '到期日：${policy['expiryDate']}'),
                if ('${policy['note'] ?? ''}'.isNotEmpty) Text('${policy['note']}'),
              ],
              const SizedBox(height: 10),
              OutlinedButton.icon(onPressed: () => _edit(policy),
                icon: const Icon(Icons.edit_outlined),
                label: Text(company.isEmpty ? '新增保單' : '修改保單')),
            ]))),
          const SizedBox(height: 10),
          Card(child: ListTile(
            leading: const Icon(Icons.receipt_long, color: green),
            title: const Text('整理理賠資料'),
            subtitle: const Text('從已存看診紀錄挑選，供申請前核對'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => MedicalClaimSelectorPage(petId: widget.petId))),
          )),
          const SizedBox(height: 20),
          const Text('實際看診紀錄與理賠試算',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('只根據已儲存的看診日期、實際費用與你填入的保單條款試算。'
            '計算方式：實際費用扣除每次自負額，乘可給付比例，再以每次上限與本年度剩餘額度為上限。'
            '每筆各自試算，尚未扣除其他看診已使用的額度；等待期、除外責任、指定醫院及事故定義仍需人工核對。'
            '結果不是核賠金額，也不代表可申請。'),
          const SizedBox(height: 8),
          _claimEstimates(policy),
          const SizedBox(height: 20),
          const Text('申請流程提醒',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const Card(child: Padding(padding: EdgeInsets.all(14), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('1. 看診時確認是否符合保單指定醫院、等待期與保障項目。'),
              SizedBox(height: 8),
              Text('2. 向醫院索取診斷證明、費用明細與收據，核對飼主和寵物資料。'),
              SizedBox(height: 8),
              Text('3. 保存就醫證明與收據，向保險公司取得申請書並確認期限。'),
              SizedBox(height: 8),
              Text('4. 依保險公司要求送件，保存正本、補件通知與核賠結果。'),
            ]))),
          const SizedBox(height: 12),
          const Text('常見應備資料',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const Card(child: Padding(padding: EdgeInsets.all(14), child: Text(
            '理賠申請書、飼主身分證明、存摺封面、寵物登記證、'
            '獸醫診斷證明與檢驗資料、醫療費用明細和收據正本。'
            '部分方案會要求晶片號碼、醫院及獸醫師用印，或提供數位紀錄替代。'
            '實際文件及期限以你投保的保險公司公告與條款為準。'))),
          const SizedBox(height: 22),
          const Text('保單方案簡介', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          const Text('以下為各公司方案簡介，點卡片下方連結查看官方商品頁。'
            '投保前請核對等待期、除外責任、額度、指定獸醫院與目前是否受理。'),
          const SizedBox(height: 8),
          _officialProducts(),
        ]);
      },
    ),
  );
}
