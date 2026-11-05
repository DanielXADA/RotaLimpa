import 'package:flutter/material.dart';

String adminSearchText(String text) {
  const accents = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const plain = 'aaaaaeeeeiiiiooooouuuuc';
  return text.toLowerCase().trim().split('').map((c) {
    final index = accents.indexOf(c);
    return index < 0 ? c : plain[index];
  }).join();
}

Future<int?> showAdminQuickNavigation(
  BuildContext context, {
  required List<String> titles,
  required List<IconData> icons,
}) => showDialog<int>(
  context: context,
  builder: (_) => _NavigationDialog(titles: titles, icons: icons),
);

class _NavigationDialog extends StatefulWidget {
  const _NavigationDialog({required this.titles, required this.icons});
  final List<String> titles;
  final List<IconData> icons;
  @override
  State<_NavigationDialog> createState() => _NavigationDialogState();
}

class _NavigationDialogState extends State<_NavigationDialog> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final matches = [
      for (var i = 0; i < widget.titles.length; i++)
        if (adminSearchText(widget.titles[i]).contains(adminSearchText(query)))
          i,
    ];
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 650),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Ir para uma área',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  CloseButton(onPressed: () => Navigator.pop(context)),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                autofocus: true,
                onChanged: (value) => setState(() => query = value),
                onSubmitted: (_) {
                  if (matches.isNotEmpty) Navigator.pop(context, matches.first);
                },
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Buscar telas da plataforma',
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: matches.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text('Nenhuma área encontrada.'),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: matches.length,
                        itemBuilder: (context, index) {
                          final i = matches[index];
                          return ListTile(
                            leading: Icon(widget.icons[i]),
                            title: Text(widget.titles[i]),
                            trailing: const Icon(Icons.arrow_forward, size: 18),
                            onTap: () => Navigator.pop(context, i),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
