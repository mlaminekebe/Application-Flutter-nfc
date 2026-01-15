import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:googleapis_auth/auth_io.dart' as auth;
import 'package:googleapis/sheets/v4.dart' as sheets;

class GoogleSheetsApi {

  // 1. Mettez l'ID de votre feuille ici (copié depuis l'URL)
  static const _spreadsheetId = '1tbWnNSx3J-OAM7rrAxU_YLM97z2zMFtV055nS66Ig3c';

  // 2. Définir les permissions
  static const _scopes = [sheets.SheetsApi.spreadsheetsScope];

  // 3. Fonction pour s'authentifier (utilise le fichier JSON)
  Future<auth.AutoRefreshingAuthClient?> _getAuthClient() async {
    try {
      final jsonString = await rootBundle.loadString('assets/credentials.json');
      final credentialsJson = json.decode(jsonString);

      final credentials = auth.ServiceAccountCredentials.fromJson(credentialsJson);

      final client = await auth.clientViaServiceAccount(credentials, _scopes);
      return client;
    } catch (e) {
      print('Erreur lors de l\'authentification : $e');
      return null;
    }
  }

  // 4. Fonction pour ajouter une nouvelle ligne
  Future<bool> appendData(List<dynamic> rowData) async {
    final client = await _getAuthClient();
    if (client == null) {
      print("Erreur d'authentification");
      return false;
    }

    final api = sheets.SheetsApi(client);

    // Le nom de votre feuille (ex: 'Feuille1')
    final String range = 'données etudiants';

    var values = sheets.ValueRange.fromJson({
      'values': [ rowData ] // Les données à ajouter
    });

    try {
      await api.spreadsheets.values.append(
          values,
          _spreadsheetId,
          range,
          valueInputOption: 'USER_ENTERED'
      );
      print('Données ajoutées !');
      client.close();
      return true;
    } catch (e) {
      print('Erreur lors de l\'ajout des données : $e');
      client.close();
      return false;
    }
  }

  // 5. Fonction pour lire des données (exemple)
  Future<List<List<dynamic>>?> readData() async {
    final client = await _getAuthClient();
    if (client == null) {
      print("Erreur d'authentification");
      return null;
    }

    final api = sheets.SheetsApi(client);

    // Exemple : lire la plage A1 à C10 de 'Feuille1'
    final String range = 'données etudiants!A1:C10';

    try {
      final result = await api.spreadsheets.values.get(
        _spreadsheetId,
        range,
      );
      print('Données lues : ${result.values}');
      client.close();
      return result.values;
    } catch (e) {
      print('Erreur lors de la lecture des données : $e');
      client.close();
      return null;
    }
  }

  // 6. NOUVELLE FONCTION : Lire toutes les valeurs d'une colonne
  Future<List<String>> readColumn(String columnName) async {
    final client = await _getAuthClient();
    if (client == null) {
      print("Erreur d'authentification");
      return [];
    }

    final api = sheets.SheetsApi(client);

    // IMPORTANT : Mettez le bon nom de votre feuille ici (ex: 'Feuil1')
    // Le range 'Feuil1!A:A' signifie "Toute la colonne A de la feuille 'Feuil1'"
    final String range = 'données etudiants!$columnName:$columnName';

    try {
      final result = await api.spreadsheets.values.get(
        _spreadsheetId,
        range,
      );

      client.close();

      if (result.values == null) {
        return []; // La colonne est vide
      }

      // Convertir la List<List<dynamic>> en une simple List<String>
      List<String> columnData = [];
      for (var row in result.values!) {
        if (row.isNotEmpty) {
          columnData.add(row[0].toString());
        }
      }
      return columnData;

    } catch (e) {
      print('Erreur lors de la lecture de la colonne : $e');
      client.close();
      return [];
    }
  }


  // 7. FONCTION MODIFIÉE : Trouver un nom par l'UID (stocké en Colonne D)
  Future<String?> findStudentNameByNfcUid(String uidToCheck) async {
    final client = await _getAuthClient();
    if (client == null) {
      print("Erreur d'authentification");
      return null;
    }
    final api = sheets.SheetsApi(client);

    // On lit les colonnes Nom (C) et Mac (D).
    final String range = 'données etudiants!C:D'; // <-- MODIFICATION

    try {
      final result = await api.spreadsheets.values.get(
        _spreadsheetId,
        range,
      );
      client.close();

      if (result.values == null) {
        print("La feuille est vide ou n'a pas pu être lue.");
        return null;
      }

      final uidUpper = uidToCheck.toUpperCase();

      // Parcourt chaque ligne lue.
      // row[0] = Nom (Colonne C)
      // row[1] = Mac (Colonne D) <-- MODIFICATION
      for (int i = 0; i < result.values!.length; i++) {
        final row = result.values![i];

        // row[0] = Nom, row[1] = Mac
        if (row.length == 2 && row[1] != null) {
          String nfcUidFromSheet = row[1].toString().toUpperCase();

          if (nfcUidFromSheet == uidUpper) {
            // ⚡ Mettre à jour la date de scan
            await updateLastScan(i + 2); // +2 car on a sauté l'entête et l'index commence à 0

            return row[0].toString();
          }
        }
      }


      print("UID non trouvé dans la feuille.");
      return null;

    } catch (e) {
      print('Erreur lors de la recherche de l\'UID : $e');
      client.close();
      return null;
    }
  }
  // 8. Récupérer la liste de présence par date (pour le PDF)
  Future<List<Map<String, String>>> getPresenceByDate(String date) async {
    final client = await _getAuthClient();
    if (client == null) return [];

    final api = sheets.SheetsApi(client);
    final String range = 'données etudiants!A:G';

    final result = await api.spreadsheets.values.get(_spreadsheetId, range);
    client.close();

    if (result.values == null) return [];

    List<Map<String, String>> resultList = [];

    for (int i = 1; i < result.values!.length; i++) {
      final row = result.values![i];

      final dateAjout = row.length > 6 ? row[6]?.toString() ?? "" : "";

      if (dateAjout.startsWith(date)) {
        resultList.add({
          'N° Etudiant': row.length > 0 ? row[0]?.toString() ?? '' : '',
          'Prénom': row.length > 1 ? row[1]?.toString() ?? '' : '',
          'Nom': row.length > 2 ? row[2]?.toString() ?? '' : '',
          'Mac NFC': row.length > 3 ? row[3]?.toString() ?? '' : '',
          'QR': row.length > 4 ? row[4]?.toString() ?? '' : '',
          'date_ajout': dateAjout,
        });
      }
    }

    return resultList;
  }

  Future<void> updateLastScan(int rowIndex) async {
    final client = await _getAuthClient();
    if (client == null) return;

    final api = sheets.SheetsApi(client);
    final now = DateTime.now().toIso8601String();

    final range = 'données etudiants!F$rowIndex'; // colonne F = date_ajout

    final values = sheets.ValueRange.fromJson({
      "values": [
        [now]
      ]
    });

    await api.spreadsheets.values.update(
      values,
      _spreadsheetId,
      range,
      valueInputOption: "USER_ENTERED",
    );

    client.close();
  }
  Future<String?> findStudentNameByQr(String qrValue) async {
    final client = await _getAuthClient();
    if (client == null) {
      print("Erreur d'authentification");
      return null;
    }

    final api = sheets.SheetsApi(client);

    // On lit toutes les colonnes pertinentes (ici A à F, à ajuster selon ta feuille)
    final String range = 'données etudiants!A:F';

    try {
      final result = await api.spreadsheets.values.get(
        _spreadsheetId,
        range,
      );

      client.close();

      if (result.values == null) {
        print("La feuille est vide ou n'a pas pu être lue.");
        return null;
      }

      // Parcourt chaque ligne
      for (int i = 0; i < result.values!.length; i++) {
        final row = result.values![i];

        // Ajuste les indices selon la feuille :
        // row[2] = Nom
        // row[4] = QR
        if (row.length > 4 && row[4] != null) {
          String qrFromSheet = row[4].toString();
          if (qrFromSheet == qrValue) {
            // ⚡ Mettre à jour la date de scan si besoin
            await updateLastScan(i + 2); // +2 pour correspondre à l’index de la feuille
            return row[2].toString();    // retourne le nom
          }
        }
      }

      print("QR code non trouvé dans la feuille.");
      return null;
    } catch (e) {
      print('Erreur lors de la recherche du QR : $e');
      client.close();
      return null;
    }
  }
  Future<int?> findRowByStudentNumber(String studentNumber) async {
    final client = await _getAuthClient();
    if (client == null) return null;

    final api = sheets.SheetsApi(client);
    final range = 'données etudiants!A:A';

    final result = await api.spreadsheets.values.get(
      _spreadsheetId,
      range,
    );

    client.close();

    if (result.values == null) return null;

    for (int i = 0; i < result.values!.length; i++) {
      if (result.values![i].isNotEmpty &&
          result.values![i][0].toString() == studentNumber) {
        return i + 1; // index réel Google Sheets
      }
    }

    return null;
  }
  Future<bool> updateStudentFields({
    required int rowIndex,
    String? nfc,
    String? qr,
  }) async {
    final client = await _getAuthClient();
    if (client == null) return false;

    final api = sheets.SheetsApi(client);

    List<List<dynamic>> updates = [];

    if (nfc != null && nfc.isNotEmpty) {
      updates.add(['D$rowIndex', nfc]);
    }

    if (qr != null && qr.isNotEmpty) {
      updates.add(['E$rowIndex', qr]);
    }

    for (var u in updates) {
      await api.spreadsheets.values.update(
        sheets.ValueRange.fromJson({'values': [[u[1]]]}),
        _spreadsheetId,
        'données etudiants!${u[0]}',
        valueInputOption: 'USER_ENTERED',
      );
    }

    client.close();
    return true;
  }


}