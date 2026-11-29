/// Google accounts that receive admin rights after sign-in.
class AdminEmails {
  static const allowed = <String>{
    'rehetkalsi5@gmail.com',
    'ketparik@gmail.com',
  };

  static bool isAdminEmail(String? email) {
    if (email == null) return false;
    return allowed.contains(email.trim().toLowerCase());
  }
}
