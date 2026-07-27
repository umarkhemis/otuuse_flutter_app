"""
Adds driver location error display to driver_home_screen.dart.
Run from WSL.
"""

path = "/mnt/c/Users/HP PROBOOK/projects/otuuse_transport_app/lib/features/driver/screens/driver_home_screen.dart"
with open(path) as f:
    content = f.read()

# Show locationError warning below the availability card
old = "              _AvailabilityCard(state: state),"
new = """              _AvailabilityCard(state: state),
              if (state.locationError != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.location_off_outlined,
                          size: 16, color: Colors.orange.shade800),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.locationError!,
                          style: TextStyle(
                              fontSize: 12, color: Colors.orange.shade900),
                        ),
                      ),
                    ],
                  ),
                ),
              ],"""

if old in content:
    content = content.replace(old, new, 1)
    with open(path, "w") as f:
        f.write(content)
    print("Done - locationError warning added to driver_home_screen.dart")
else:
    print("WARNING: _AvailabilityCard anchor not found")
