$file = "d:\dishcovery\lib\screens\home_screen.dart"
$content = [System.IO.File]::ReadAllText($file, [System.Text.Encoding]::UTF8)

$widget = @"

// T&C ROW WIDGET
class _TncRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _TncRow({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.orange),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13, color: Colors.black87))),
        ],
      ),
    );
  }
}
"@

$content = $content + $widget
[System.IO.File]::WriteAllText($file, $content, [System.Text.Encoding]::UTF8)
Write-Host "Done"
