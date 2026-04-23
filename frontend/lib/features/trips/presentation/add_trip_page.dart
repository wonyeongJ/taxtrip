import 'package:flutter/material.dart';
import 'package:postgrest/postgrest.dart';

import 'package:taxtrip_app/features/trips/data/trips_repository.dart';

class AddTripPage extends StatefulWidget {
  const AddTripPage({super.key});

  @override
  State<AddTripPage> createState() => _AddTripPageState();
}

class _AddTripPageState extends State<AddTripPage> {
  final _name = TextEditingController();
  final _repo = TripsRepository();
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now();
  bool _busy = false;
  String? _error;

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
    final s = DateTime(_start.year, _start.month, _start.day);
    final e = DateTime(_end.year, _end.month, _end.day);

    if (name.isEmpty) {
      setState(() {
        _error = '여행 이름을 입력해 주세요.';
        _busy = false;
      });
      return;
    }
    if (e.isBefore(s)) {
      setState(() {
        _error = '종료일은 시작일 이후여야 합니다.';
        _busy = false;
      });
      return;
    }

    try {
      await _repo.create(name: name, startDate: s, endDate: e);
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('여행 추가')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: '여행 이름',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('시작일'),
              subtitle: Text(_start.toString().split(' ').first),
              trailing: const Icon(Icons.calendar_month),
              onTap: _pickStart,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('종료일'),
              subtitle: Text(_end.toString().split(' ').first),
              trailing: const Icon(Icons.calendar_month),
              onTap: _pickEnd,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy || _name.text.trim().isEmpty ? null : _save,
              child: const Text('저장'),
            ),
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
