import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:postgrest/postgrest.dart';

import 'package:taxtrip_app/features/trips/data/trips_repository.dart';

class AddTripSheet extends StatefulWidget {
  const AddTripSheet({super.key});

  @override
  State<AddTripSheet> createState() => AddTripSheetState();
}

class AddTripSheetState extends State<AddTripSheet> {
  final _name = TextEditingController();
  final _repo = TripsRepository();
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _start = d);
  }

  Future<void> _pickEnd() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _end,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _end = d);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() {
        _error = '여행 이름을 입력해 주세요.';
        _busy = false;
      });
      return;
    }
    if (_end.isBefore(_start)) {
      setState(() {
        _error = '종료일은 시작일 이후여야 합니다.';
        _busy = false;
      });
      return;
    }

    try {
      await _repo.create(name: name, startDate: _start, endDate: _end);
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('여행 등록', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: '여행 이름',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('시작일'),
              subtitle: Text(DateFormat('yyyy-MM-dd').format(_start)),
              trailing: const Icon(Icons.calendar_month),
              onTap: _pickStart,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('종료일'),
              subtitle: Text(DateFormat('yyyy-MM-dd').format(_end)),
              trailing: const Icon(Icons.calendar_month),
              onTap: _pickEnd,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('저장'),
            ),
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
