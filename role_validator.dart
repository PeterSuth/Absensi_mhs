class RoleValidator {
  static bool validateRole(String id, String role) {
    String cleanId = id.trim();

    if (role == 'admin') {
      // Admin: Wajib 16 Digit
      return cleanId.length == 16;
    } else if (role == 'dosen') {
      // Dosen: Wajib 18 Digit (NIP)
      return cleanId.length == 18;
    } else if (role == 'mahasiswa') {
      // Mahasiswa: Wajib 14 Digit (Sesuai contoh NIM kamu)
      return cleanId.length == 14;
    }

    return false;
  }
}
