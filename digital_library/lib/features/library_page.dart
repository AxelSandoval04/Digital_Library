import 'package:material_ui/material_ui.dart';
import 'package:digital_library/core/api.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({
    super.key,
    required this.api,
    required this.user,
    required this.onLogout,
  });

  final LibraryApi api;
  final LibraryUser user;
  final VoidCallback onLogout;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final _searchController = TextEditingController();
  int _tabIndex = 0;
  bool _isLoading = true;
  bool _isLoadingLoans = false;
  bool _isSearching = false;
  String? _error;
  List<LibraryBook> _books = [];
  List<ExternalBook> _externalBooks = [];
  List<LibraryLoan> _loans = [];
  final Set<int> _busyBookRequests = {};
  final Set<int> _busyLoanActions = {};
  final Set<String> _busyImports = {};

  bool get _isAdministrator => widget.user.isAdministrator;

  @override
  void initState() {
    super.initState();
    _refreshBooks();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _error = null);
    try {
      await action();
    } on LibraryApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _refreshBooks() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    await _run(() async {
      final books = await widget.api.books();
      if (mounted) setState(() => _books = books);
    });
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _searchExternal() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      setState(
        () => _error = 'Enter a title or author to search Open Library.',
      );
      return;
    }
    setState(() {
      _isSearching = true;
      _error = null;
    });
    await _run(() async {
      final results = await widget.api.searchExternalBooks(query);
      if (mounted) setState(() => _externalBooks = results);
    });
    if (mounted) setState(() => _isSearching = false);
  }

  Future<void> _refreshLoans() async {
    setState(() => _isLoadingLoans = true);
    try {
      await _run(() async {
        final loans = _isAdministrator
            ? await widget.api.allLoans()
            : await widget.api.myLoans();
        if (mounted) setState(() => _loans = loans);
      });
    } finally {
      if (mounted) setState(() => _isLoadingLoans = false);
    }
  }

  Future<void> _requestLoan(LibraryBook book) async {
    if (!_busyBookRequests.add(book.id)) return;
    setState(() {});
    try {
      await _run(() async {
        await widget.api.requestLoan(book.id);
        if (mounted) {
          _showMessage('Loan request sent for "${book.title}".');
          await _refreshLoans();
        }
      });
    } finally {
      if (mounted) setState(() => _busyBookRequests.remove(book.id));
    }
  }

  Future<void> _importBook(ExternalBook book) async {
    if (!_busyImports.add(book.externalKey)) return;
    setState(() {});
    try {
      await _run(() async {
        await widget.api.importBook(book.externalKey);
        if (mounted) {
          _showMessage('"${book.title}" added to the catalog.');
          await _refreshBooks();
        }
      });
    } finally {
      if (mounted) setState(() => _busyImports.remove(book.externalKey));
    }
  }

  Future<void> _loanAction(
    LibraryLoan loan,
    Future<LibraryLoan> Function(int) action,
    String message,
  ) async {
    if (!_busyLoanActions.add(loan.id)) return;
    setState(() {});
    try {
      await _run(() async {
        await action(loan.id);
        if (!mounted) return;
        _showMessage(message);
        await _refreshLoans();
        await _refreshBooks();
      });
    } finally {
      if (mounted) setState(() => _busyLoanActions.remove(loan.id));
    }
  }

  Future<void> _logout() async {
    await _run(() async {
      await widget.api.logout();
      if (!mounted) return;
      widget.onLogout();
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _retryCurrentTab() {
    if (_tabIndex == 0) return _refreshBooks();
    if (_tabIndex == 1) return _searchExternal();
    return _refreshLoans();
  }

  @override
  Widget build(BuildContext context) {
    final labels = _isAdministrator
        ? const ['Catalog', 'Open Library', 'Manage loans']
        : const ['Catalog', 'Open Library', 'My loans'];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Digital Library'),
        actions: [
          if (_isAdministrator) ...[
            IconButton(
              key: const Key('dashboard-button'),
              tooltip: 'Dashboard',
              onPressed: _showDashboard,
              icon: const Icon(Icons.dashboard_outlined),
            ),
            IconButton(
              key: const Key('users-button'),
              tooltip: 'Users',
              onPressed: _showUsers,
              icon: const Icon(Icons.people_outline),
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: Text(
                widget.user.fullName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          IconButton(
            key: const Key('logout-button'),
            tooltip: 'Sign out',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      floatingActionButton: _isAdministrator && _tabIndex == 0
          ? FloatingActionButton.extended(
              key: const Key('create-book-button'),
              onPressed: () => _editBook(),
              icon: const Icon(Icons.add),
              label: const Text('Add book'),
            )
          : null,
      body: Column(
        children: [
          if (_error != null)
            MaterialBanner(
              content: Text(_error!),
              leading: const Icon(Icons.error_outline),
              actions: [
                TextButton(
                  onPressed: _retryCurrentTab,
                  child: const Text('Retry'),
                ),
                TextButton(
                  onPressed: () => setState(() => _error = null),
                  child: const Text('Dismiss'),
                ),
              ],
            ),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                _buildCatalog(),
                _buildExternalSearch(),
                _buildLoans(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) {
          setState(() => _tabIndex = index);
          if (index == 2) _refreshLoans();
        },
        destinations: [
          for (var index = 0; index < labels.length; index++)
            NavigationDestination(
              icon: Icon(
                [
                  Icons.menu_book,
                  Icons.travel_explore,
                  Icons.assignment,
                ][index],
              ),
              label: labels[index],
            ),
        ],
      ),
    );
  }

  Widget _buildCatalog() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_books.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refreshBooks,
        child: ListView(
          children: const [
            SizedBox(height: 180),
            Center(child: Text('No books in the local catalog yet.')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshBooks,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _books.length,
        itemBuilder: (context, index) {
          final book = _books[index];
          return Card(
            child: ListTile(
              leading: _Cover(url: book.coverUrl),
              title: Text(book.title),
              subtitle: Text(
                '${book.author} · ${book.availableCopies ?? book.copies}/${book.copies} available',
              ),
              trailing: _isAdministrator
                  ? IconButton(
                      key: Key('edit-book-${book.id}'),
                      tooltip: 'Edit book',
                      onPressed: () => _editBook(book),
                      icon: const Icon(Icons.edit_outlined),
                    )
                  : FilledButton.tonal(
                      key: Key('request-loan-${book.id}'),
                      onPressed:
                          (book.availableCopies ?? book.copies) == 0 ||
                              _busyBookRequests.contains(book.id)
                          ? null
                          : () => _requestLoan(book),
                      child: _busyBookRequests.contains(book.id)
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Request loan'),
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildExternalSearch() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: const InputDecoration(
                    labelText: 'Search Open Library',
                    hintText: 'The Hobbit',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.search),
                  ),
                  onSubmitted: (_) => _searchExternal(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _isSearching ? null : _searchExternal,
                child: _isSearching
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Search'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _externalBooks.isEmpty
              ? const Center(
                  child: Text('Search external metadata to discover books.'),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _externalBooks.length,
                  itemBuilder: (context, index) {
                    final book = _externalBooks[index];
                    return Card(
                      child: ListTile(
                        leading: _Cover(url: book.coverUrl),
                        title: Text(book.title),
                        subtitle: Text(book.author),
                        trailing: _isAdministrator
                            ? IconButton(
                                tooltip: 'Import to local catalog',
                                key: Key('import-book-${book.externalKey}'),
                                onPressed:
                                    _busyImports.contains(book.externalKey)
                                    ? null
                                    : () => _importBook(book),
                                icon: _busyImports.contains(book.externalKey)
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.add_circle_outline),
                              )
                            : IconButton(
                                tooltip: 'Only administrators can import books',
                                onPressed: () => _showMessage(
                                  'Ask an administrator to import this book into the local catalog.',
                                ),
                                icon: const Icon(Icons.lock_outline),
                              ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildLoans() {
    if (_isLoadingLoans) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loans.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refreshLoans,
        child: ListView(
          children: [
            const SizedBox(height: 180),
            Center(
              child: Text(
                _isAdministrator
                    ? 'No loan requests.'
                    : 'You have no loan requests.',
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshLoans,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _loans.length,
        itemBuilder: (context, index) {
          final loan = _loans[index];
          final title = loan.book?.title ?? 'Book #${loan.bookId}';
          final subtitle = _isAdministrator
              ? '${loan.user?.fullName ?? 'Student #${loan.userId}'} · ${_loanStatus(loan)}'
              : _loanStatus(loan);

          return Card(
            child: ListTile(
              title: Text(title),
              subtitle: Text(subtitle),
              trailing: _loanActions(loan),
            ),
          );
        },
      ),
    );
  }

  Widget? _loanActions(LibraryLoan loan) {
    if (!_isAdministrator) return null;
    if (_busyLoanActions.contains(loan.id)) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    if (loan.status == 'pending') {
      return Wrap(
        children: [
          IconButton(
            tooltip: 'Approve loan',
            onPressed: () =>
                _loanAction(loan, widget.api.approveLoan, 'Loan approved.'),
            icon: const Icon(Icons.check_circle_outline),
          ),
          IconButton(
            tooltip: 'Reject loan',
            onPressed: () =>
                _loanAction(loan, widget.api.rejectLoan, 'Loan rejected.'),
            icon: const Icon(Icons.cancel_outlined),
          ),
        ],
      );
    }
    if (loan.status == 'approved') {
      return IconButton(
        tooltip: 'Mark as returned',
        onPressed: () => _loanAction(
          loan,
          widget.api.returnLoan,
          'Book marked as returned.',
        ),
        icon: const Icon(Icons.assignment_return),
      );
    }
    return null;
  }

  String _loanStatus(LibraryLoan loan) {
    final dueAt = loan.dueAt;
    if (loan.status == 'approved' && dueAt != null) {
      final date = DateTime.tryParse(dueAt)?.toLocal();
      if (date != null) {
        final formatted =
            '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
        return 'Approved · due $formatted';
      }
    }
    return 'Status: ${loan.status}';
  }

  Future<void> _editBook([LibraryBook? book]) async {
    final values = await showDialog<JsonMap>(
      context: context,
      builder: (context) => _BookEditorDialog(book: book),
    );
    if (values == null) return;

    await _run(() async {
      if (book == null) {
        await widget.api.createBook(values);
      } else {
        await widget.api.updateBook(book.id, values);
      }
      if (!mounted) return;
      _showMessage(
        book == null ? 'Book added to the catalog.' : 'Book updated.',
      );
      await _refreshBooks();
    });
  }

  Future<void> _showDashboard() async {
    await _run(() async {
      final dashboard = await widget.api.dashboard();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Library dashboard'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Books: ${dashboard.books}'),
              Text('Users: ${dashboard.users}'),
              Text('Pending loans: ${dashboard.pendingLoans}'),
              Text('Active loans: ${dashboard.activeLoans}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    });
  }

  Future<void> _showUsers() async {
    await _run(() async {
      final users = await widget.api.users();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Library users'),
          content: SizedBox(
            width: 420,
            child: users.isEmpty
                ? const Text('No users found.')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final user in users)
                        ListTile(
                          title: Text(user.fullName),
                          subtitle: Text(user.email),
                          trailing: Text(user.role),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    });
  }
}

class _BookEditorDialog extends StatefulWidget {
  const _BookEditorDialog({this.book});

  final LibraryBook? book;

  @override
  State<_BookEditorDialog> createState() => _BookEditorDialogState();
}

class _BookEditorDialogState extends State<_BookEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _titleController = TextEditingController(
    text: widget.book?.title ?? '',
  );
  late final _authorController = TextEditingController(
    text: widget.book?.author ?? '',
  );
  late final _copiesController = TextEditingController(
    text: '${widget.book?.copies ?? 1}',
  );
  late final _isbnController = TextEditingController(
    text: widget.book?.isbn ?? '',
  );
  late final _descriptionController = TextEditingController(
    text: widget.book?.description ?? '',
  );
  late final _coverUrlController = TextEditingController(
    text: widget.book?.coverUrl ?? '',
  );

  @override
  void dispose() {
    _titleController.dispose();
    _authorController.dispose();
    _copiesController.dispose();
    _isbnController.dispose();
    _descriptionController.dispose();
    _coverUrlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.book == null ? 'Add local book' : 'Edit book'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(_titleController, 'Title', required: true),
                _field(_authorController, 'Author', required: true),
                _field(
                  _copiesController,
                  'Copies',
                  keyboardType: TextInputType.number,
                  required: true,
                  validator: (value) {
                    final copies = int.tryParse(value ?? '');
                    return copies == null || copies < 0
                        ? 'Enter a whole number of 0 or more'
                        : null;
                  },
                ),
                _field(_isbnController, 'ISBN'),
                _field(_descriptionController, 'Description', maxLines: 3),
                _field(_coverUrlController, 'Cover URL'),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('save-book-button'),
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator:
            validator ??
            (value) => required && (value == null || value.trim().isEmpty)
                ? 'Enter ${label.toLowerCase()}'
                : null,
      ),
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final values = <String, dynamic>{
      'title': _titleController.text.trim(),
      'author': _authorController.text.trim(),
      'copies': int.parse(_copiesController.text),
    };
    final isbn = _isbnController.text.trim();
    final description = _descriptionController.text.trim();
    final coverUrl = _coverUrlController.text.trim();

    if (isbn.isNotEmpty) {
      values['isbn'] = isbn;
    } else if (widget.book != null) {
      values['isbn'] = null;
    }
    if (description.isNotEmpty) {
      values['description'] = description;
    } else if (widget.book != null) {
      values['description'] = null;
    }
    if (coverUrl.isNotEmpty) {
      values['coverUrl'] = coverUrl;
    } else if (widget.book != null) {
      values['coverUrl'] = null;
    }
    Navigator.pop(context, values);
  }
}

class _Cover extends StatelessWidget {
  const _Cover({this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 58,
      child: url == null
          ? const Icon(Icons.book_outlined)
          : Image.network(
              url!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Icon(Icons.book_outlined),
            ),
    );
  }
}
