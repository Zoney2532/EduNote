import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const EduNoteApp());
}

const _ink = Color(0xFFEAF1ED);
const _mutedInk = Color(0xFFAAB7B0);
const _paper = Color(0xFF111714);
const _surface = Color(0xFF1A231F);
const _green = Color(0xFF77A68B);
const _line = Color(0xFF2E3B35);
const _logoAsset =
    'logo/notes-icon-in-trendy-flat-style-isolated-on-white-background-notes-silhouette-symbol-for-your-website-design-logo-app-ui-illustration-eps10-free-vector.jpg';
const _legacyDefaultSubjects = {
  'Biology',
  'History',
  'Math',
  'Literature',
  'Other',
};
const _subjectColors = [
  Color(0xFF34483E),
  Color(0xFF4A4032),
  Color(0xFF41445A),
  Color(0xFF513D3C),
  Color(0xFF36504F),
];

class EduNoteApp extends StatelessWidget {
  const EduNoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EduNote',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _paper,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _green,
          brightness: Brightness.dark,
          surface: _paper,
        ),
        iconTheme: const IconThemeData(color: _mutedInk),
        appBarTheme: const AppBarTheme(
          backgroundColor: _paper,
          foregroundColor: _ink,
          surfaceTintColor: Colors.transparent,
          iconTheme: IconThemeData(color: _ink),
        ),
        dialogTheme: const DialogThemeData(
          backgroundColor: _surface,
          surfaceTintColor: Colors.transparent,
        ),
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            color: _ink,
            fontSize: 32,
            fontWeight: FontWeight.w700,
            height: 1.15,
            letterSpacing: -1,
          ),
          titleLarge: TextStyle(
            color: _ink,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
          bodyMedium: TextStyle(color: _mutedInk, height: 1.45),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 15,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _green, width: 1.5),
          ),
        ),
      ),
      home: const NotesHomePage(),
    );
  }
}

class Note {
  const Note({
    required this.id,
    required this.title,
    required this.body,
    required this.subject,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String body;
  final String subject;
  final DateTime updatedAt;

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'subject': subject,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory Note.fromJson(Map<String, dynamic> json) => Note(
    id: json['id'] as String,
    title: json['title'] as String,
    body: json['body'] as String,
    subject: json['subject'] as String,
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );
}

class NotesHomePage extends StatefulWidget {
  const NotesHomePage({super.key});

  @override
  State<NotesHomePage> createState() => _NotesHomePageState();
}

class _NotesHomePageState extends State<NotesHomePage> {
  static const _storageKey = 'edunote_data';

  List<Note> _notes = [];
  List<String> _subjects = [];
  String _selectedSubject = 'All notes';
  String _searchQuery = '';
  bool _searchOpen = false;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  Future<void> _loadNotes() async {
    setState(() {
      _loadError = null;
    });
    try {
      final preferences = await SharedPreferences.getInstance();
      final storedData = preferences.getString(_storageKey);
      if (storedData != null) {
        final data = jsonDecode(storedData) as Map<String, dynamic>;
        final savedSubjects = (data['subjects'] as List<dynamic>)
            .cast<String>()
            .where((subject) => !_legacyDefaultSubjects.contains(subject))
            .toList();
        final savedNotes = (data['notes'] as List<dynamic>)
            .map((item) => Note.fromJson(item as Map<String, dynamic>))
            .toList();
        if (!mounted) return;
        setState(() {
          _subjects = savedSubjects;
          _notes = savedNotes;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error);
    }
  }

  Future<void> _persist({
    required List<Note> notes,
    required List<String> subjects,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _storageKey,
      jsonEncode({
        'subjects': subjects,
        'notes': notes.map((note) => note.toJson()).toList(),
      }),
    );
    if (!saved) throw StateError('Your changes could not be saved.');
    if (!mounted) return;
    setState(() {
      _notes = notes;
      _subjects = subjects;
    });
  }

  Future<void> _openEditor([Note? note]) async {
    final result = await Navigator.of(context).push<Note>(
      MaterialPageRoute(
        builder: (_) => NoteEditorPage(
          note: note,
          subjects: List.of(_subjects),
          onCreateSubject: _createSubject,
          onDelete: note == null ? null : () => _deleteNote(note),
        ),
      ),
    );
    if (result == null) return;
    final notes = List<Note>.of(_notes);
    final index = notes.indexWhere((item) => item.id == result.id);
    if (index == -1) {
      notes.insert(0, result);
    } else {
      notes[index] = result;
    }
    notes.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    try {
      await _persist(notes: notes, subjects: _subjects);
    } catch (error) {
      _showError('Could not save your note: $error');
    }
  }

  Future<String?> _createSubject(String value) async {
    final subject = value.trim();
    if (subject.isEmpty) return null;
    final existing = _subjects.where(
      (item) => item.toLowerCase() == subject.toLowerCase(),
    );
    if (existing.isNotEmpty) return existing.first;

    final subjects = [..._subjects, subject];
    try {
      await _persist(notes: _notes, subjects: subjects);
      return subject;
    } catch (error) {
      _showError('Could not save the subject: $error');
      return null;
    }
  }

  Future<void> _deleteNote(Note note) async {
    final notes = _notes.where((item) => item.id != note.id).toList();
    try {
      await _persist(notes: notes, subjects: _subjects);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      _showError('Could not delete the note: $error');
    }
  }

  Future<void> _deleteSubject(String subject) async {
    final noteCount = _notes.where((note) => note.subject == subject).length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete subject?'),
        content: Text(
          noteCount == 0
              ? 'Delete "$subject"?'
              : 'Delete "$subject" and $noteCount ${noteCount == 1 ? 'note' : 'notes'} in this subject?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final subjects = _subjects.where((item) => item != subject).toList();
    final notes = _notes.where((note) => note.subject != subject).toList();
    try {
      await _persist(notes: notes, subjects: subjects);
      if (_selectedSubject == subject) {
        setState(() => _selectedSubject = 'All notes');
      }
    } catch (error) {
      _showError('Could not delete the subject: $error');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  List<Note> get _visibleNotes {
    final query = _searchQuery.trim().toLowerCase();
    return _notes.where((note) {
      final matchesSubject =
          _selectedSubject == 'All notes' || note.subject == _selectedSubject;
      final matchesSearch =
          query.isEmpty ||
          note.title.toLowerCase().contains(query) ||
          note.body.toLowerCase().contains(query) ||
          note.subject.toLowerCase().contains(query);
      return matchesSubject && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('new-note-button'),
        onPressed: _loadError != null ? null : () => _openEditor(),
        backgroundColor: _green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'New note',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: _loadError != null
                ? _LoadErrorView(onRetry: _loadNotes)
                : _buildNotesPage(),
          ),
        ),
      ),
    );
  }

  Widget _buildNotesPage() {
    final notes = _visibleNotes;
    return CustomScrollView(
      key: const Key('notes-home'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Image.asset(
                      _logoAsset,
                      key: const Key('app-logo'),
                      semanticLabel: 'EduNote logo',
                      width: 38,
                      height: 38,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 11),
                  const Text(
                    'EDUNOTE',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: _searchOpen ? 'Close search' : 'Search notes',
                    onPressed: () {
                      setState(() {
                        _searchOpen = !_searchOpen;
                        if (!_searchOpen) _searchQuery = '';
                      });
                    },
                    icon: Icon(
                      _searchOpen ? Icons.close_rounded : Icons.search_rounded,
                      color: _ink,
                    ),
                  ),
                ],
              ),
              if (_searchOpen) ...[
                const SizedBox(height: 16),
                TextField(
                  autofocus: true,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: const InputDecoration(
                    hintText: 'Search your notes',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ],
              const SizedBox(height: 34),
              Text(
                'A little space for\nbig ideas.',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 9),
              Text(
                _notes.isEmpty
                    ? 'Keep your class notes together, simply.'
                    : '${_notes.length} ${_notes.length == 1 ? 'note' : 'notes'} saved in your space.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 30),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _SubjectChip(
                      label: 'All notes',
                      selected: _selectedSubject == 'All notes',
                      onTap: () =>
                          setState(() => _selectedSubject = 'All notes'),
                    ),
                    ..._subjects.map(
                      (subject) => Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _SubjectChip(
                          label: subject,
                          selected: _selectedSubject == subject,
                          onTap: () =>
                              setState(() => _selectedSubject = subject),
                          onDelete: () => _deleteSubject(subject),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Text(
                    'Your notes',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(width: 9),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${notes.length}',
                      style: const TextStyle(
                        color: _mutedInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
            ]),
          ),
        ),
        if (notes.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyNotesView(
              hasNotes: _notes.isNotEmpty,
              onCreate: () => _openEditor(),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 110),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.crossAxisExtent > 650 ? 2 : 1;
                return SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _NoteCard(
                      note: notes[index],
                      onTap: () => _openEditor(notes[index]),
                    ),
                    childCount: notes.length,
                  ),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 178,
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _SubjectChip extends StatelessWidget {
  const _SubjectChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.onDelete,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: selected ? _green : _surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: selected ? _green : _line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                14,
                10,
                onDelete == null ? 14 : 4,
                10,
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : _mutedInk,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ),
          if (onDelete != null)
            IconButton(
              key: Key('delete-subject-$label'),
              onPressed: onDelete,
              tooltip: 'Delete $label',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 28, height: 40),
              icon: Icon(
                Icons.close_rounded,
                size: 16,
                color: selected ? Colors.white : _mutedInk,
              ),
            ),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.note, required this.onTap});

  final Note note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color:
                          _subjectColors[note.subject.hashCode.abs() %
                              _subjectColors.length],
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      note.subject,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.arrow_outward_rounded,
                    size: 16,
                    color: _mutedInk,
                  ),
                ],
              ),
              const SizedBox(height: 13),
              Text(
                note.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (note.body.isNotEmpty) ...[
                const SizedBox(height: 5),
                Expanded(
                  child: Text(
                    note.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _mutedInk,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              Text(
                _formatDate(note.updatedAt),
                style: const TextStyle(color: _mutedInk, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyNotesView extends StatelessWidget {
  const _EmptyNotesView({required this.hasNotes, required this.onCreate});

  final bool hasNotes;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 12, 32, 100),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(23),
              ),
              child: const Icon(
                Icons.sticky_note_2_outlined,
                color: _green,
                size: 30,
              ),
            ),
            const SizedBox(height: 17),
            Text(
              hasNotes ? 'No notes in this subject' : 'Start with a blank page',
              style: const TextStyle(
                color: _ink,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              hasNotes
                  ? 'Try another subject to find what you need.'
                  : 'Add a thought, a lesson, or a reminder.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _mutedInk, fontSize: 13),
            ),
            if (!hasNotes) ...[
              const SizedBox(height: 18),
              TextButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text('Create your first note'),
                style: TextButton.styleFrom(foregroundColor: _green),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LoadErrorView extends StatelessWidget {
  const _LoadErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, color: _green, size: 36),
            const SizedBox(height: 14),
            const Text(
              'Your notes could not be loaded.',
              style: TextStyle(color: _ink, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            TextButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

class NoteEditorPage extends StatefulWidget {
  const NoteEditorPage({
    super.key,
    required this.note,
    required this.subjects,
    required this.onCreateSubject,
    required this.onDelete,
  });

  final Note? note;
  final List<String> subjects;
  final Future<String?> Function(String) onCreateSubject;
  final Future<void> Function()? onDelete;

  @override
  State<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<NoteEditorPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;
  late List<String> _subjects;
  late String _selectedSubject;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.note?.title ?? '');
    _bodyController = TextEditingController(text: widget.note?.body ?? '');
    _subjects = List.of(widget.subjects);
    _selectedSubject = _subjects.contains(widget.note?.subject)
        ? widget.note!.subject
        : _subjects.isEmpty
        ? ''
        : _subjects.first;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _addSubject() async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => const _CreateSubjectDialog(),
    );
    if (value == null || !mounted) return;

    final subject = await widget.onCreateSubject(value);
    if (subject == null || !mounted) return;
    setState(() {
      if (!_subjects.contains(subject)) _subjects.add(subject);
      _selectedSubject = subject;
    });
  }

  void _saveNote() {
    final title = _titleController.text.trim();
    if (title.isEmpty || _selectedSubject.isEmpty) return;
    final now = DateTime.now();
    Navigator.of(context).pop(
      Note(
        id: widget.note?.id ?? now.microsecondsSinceEpoch.toString(),
        title: title,
        body: _bodyController.text.trim(),
        subject: _selectedSubject,
        updatedAt: now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _paper,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Text(
          widget.note == null ? 'New note' : 'Edit note',
          style: const TextStyle(
            color: _ink,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          if (widget.onDelete != null)
            IconButton(
              tooltip: 'Delete note',
              onPressed: _confirmDelete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_subjects.isEmpty)
                  OutlinedButton.icon(
                    key: const Key('create-subject-button'),
                    onPressed: _addSubject,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Name your first subject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _green,
                      minimumSize: const Size.fromHeight(54),
                      side: const BorderSide(color: _line),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: const Key('subject-selector'),
                          initialValue: _selectedSubject,
                          decoration: const InputDecoration(
                            labelText: 'Subject',
                            prefixIcon: Icon(Icons.sell_outlined),
                          ),
                          items: _subjects
                              .map(
                                (subject) => DropdownMenuItem(
                                  value: subject,
                                  child: Text(subject),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _selectedSubject = value);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        key: const Key('create-subject-button'),
                        tooltip: 'Create subject',
                        onPressed: _addSubject,
                        style: IconButton.styleFrom(
                          backgroundColor: _surface,
                          foregroundColor: _green,
                          side: const BorderSide(color: _line),
                          fixedSize: const Size(54, 54),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                const SizedBox(height: 18),
                TextField(
                  key: const Key('note-title-field'),
                  controller: _titleController,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 100,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Give your note a title',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: TextField(
                    key: const Key('note-body-field'),
                    controller: _bodyController,
                    expands: true,
                    maxLines: null,
                    textCapitalization: TextCapitalization.sentences,
                    textAlignVertical: TextAlignVertical.top,
                    decoration: const InputDecoration(
                      hintText: 'Write something worth remembering...',
                      alignLabelWithHint: true,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  key: const Key('save-note-button'),
                  onPressed:
                      _titleController.text.trim().isEmpty ||
                          _selectedSubject.isEmpty
                      ? null
                      : _saveNote,
                  style: FilledButton.styleFrom(
                    backgroundColor: _green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  child: const Text(
                    'Save note',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this note?'),
        content: const Text('This note will be removed from your collection.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep note'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) await widget.onDelete?.call();
  }
}

class _CreateSubjectDialog extends StatefulWidget {
  const _CreateSubjectDialog();

  @override
  State<_CreateSubjectDialog> createState() => _CreateSubjectDialogState();
}

class _CreateSubjectDialogState extends State<_CreateSubjectDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create a subject'),
      content: TextField(
        key: const Key('create-subject-field'),
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(hintText: 'e.g. Chemistry'),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Add subject'),
        ),
      ],
    );
  }
}

String _formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}';
}
