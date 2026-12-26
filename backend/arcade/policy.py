"""Public, script-free privacy page and a same-origin account erasure tool."""

import html
import os
import re
from pathlib import Path

from fastapi import APIRouter
from fastapi.responses import FileResponse, HTMLResponse

router = APIRouter()
STATIC = Path(__file__).parent / "static"


def settings() -> dict[str, str]:
    local = os.getenv("SNAPJOLT_LOCAL") == "1"
    if local:
        return {
            "email": "support@example.test",
            "publisher": "SnapJolt Lab",
            "api_key": "demo-snapjolt-emulator-only",
            "auth_url": "http://127.0.0.1:19139/identitytoolkit.googleapis.com/v1/accounts",
        }
    result = {
        "email": os.environ["SNAPJOLT_SUPPORT_EMAIL"],
        "publisher": os.environ["SNAPJOLT_PUBLISHER"],
        "api_key": os.environ["SNAPJOLT_WEB_API_KEY"],
        "auth_url": "https://identitytoolkit.googleapis.com/v1/accounts",
    }
    if (
        not re.fullmatch(r"[\w.+-]+@[\w.-]+\.[a-zA-Z]{2,}", result["email"])
        or result["email"].endswith(".test")
        or not result["publisher"].strip()
        or not re.fullmatch(r"AIza[\w-]{30,45}", result["api_key"])
    ):
        raise RuntimeError(
            "Configure the public publisher, support email and Firebase web API key."
        )
    return result


def page(
    title: str, body: str, config: dict[str, str], french: bool, script: bool = False
) -> HTMLResponse:
    lang = "fr" if french else "en"
    switch = "?lang=en" if french else "?lang=fr"
    switch_text = "English" if french else "Français"
    email = html.escape(config["email"], quote=True)
    owner = html.escape(config["publisher"])
    src = '<script src="/account/action.js" defer></script>' if script else ""
    notice = ""
    if os.getenv("SNAPJOLT_LOCAL") == "1":
        notice = (
            "<p class='notice'>"
            + (
                "Test local. Utilise un compte de test."
                if french
                else "Local test environment. Use a test account."
            )
            + "</p>"
        )
    markup = f"""<!doctype html>
<html lang="{lang}"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>SnapJolt · {title}</title>
<link rel="stylesheet" href="/account/style.css">{src}</head>
<body><main><header><strong>Snap<span>Jolt</span></strong>
<a href="{switch}">{switch_text}</a></header>
<h1>{title}</h1>{notice}{body}
<footer>{owner} &nbsp; · &nbsp; <a href="mailto:{email}">{email}</a></footer>
</main></body></html>"""
    auth_origin = (
        "http://127.0.0.1:19139"
        if os.getenv("SNAPJOLT_LOCAL") == "1"
        else ("https://identitytoolkit.googleapis.com")
    )
    return HTMLResponse(
        markup,
        headers={
            "Content-Security-Policy": "default-src 'none'; script-src 'self'; style-src 'self'; "
            f"connect-src 'self' {auth_origin}; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
            "X-Frame-Options": "DENY",
            "Permissions-Policy": "camera=(), microphone=(), geolocation=()",
        },
    )


@router.get("/privacy")
def privacy(lang: str = "en"):
    config = settings()
    owner = html.escape(config["publisher"])
    french = lang == "fr"
    if french:
        body = f"""<p>{owner} fournit SnapJolt, trois jeux de caméra. Cette page décrit les données
utilisées par le service.</p>
<h2>Compte et classement</h2><p>Firebase Authentication gère l’adresse e-mail et le mot de passe.
Cloud Firestore enregistre tes nom, prénom, e-mail, pseudo, avatar, parties, badges et scores.
Les autres joueurs connectés voient ton pseudo, ton avatar, ton score total et ton nombre de parties,
sans ton nom ni ton adresse e-mail.</p>
<h2>Photos</h2><p>La caméra s’active uniquement pour jouer. Le déclencheur envoie une photo compressée
sans métadonnées au serveur. L’analyse recherche des gestes ou des objets, sans identification des
personnes. L’image sert à vérifier le tour et à afficher un aperçu temporaire. Le serveur ne crée pas
de photothèque et n’utilise pas les images pour entraîner les modèles. Une partie en pause conserve
les résultats de reconnaissance utiles à sa reprise.</p>
<p>MediaPipe s’exécute sur le serveur SnapJolt. Il peut transmettre à Google des mesures d’utilisation
et de performance telles que le nombre d’analyses, le type de support et les caractéristiques
techniques du serveur. Ces mesures ne contiennent pas les photos. Consulte les
<a href="https://developers.google.com/edge/mediapipe/legal/tos">conditions de MediaPipe</a>.</p>
<h2>Fonctionnement et conservation</h2><p>Le service utilise Google Firebase et l’hébergement du serveur
pour traiter les requêtes. Ces services peuvent traiter des informations techniques comme l’adresse IP,
les identifiants de connexion et les journaux de fonctionnement. SnapJolt n’intègre ni publicité ni
outil de suivi publicitaire et ne vend pas tes données. Les préférences restent sur cet appareil.
Les notifications locales sont facultatives et tu peux retirer les permissions dans les réglages.
Si tu partages une carte de score, elle contient le jeu et tes résultats, sans nom ni photo.
La destination de ton choix applique ses propres règles de confidentialité.</p>
<h2>Suppression</h2><p>Les informations de compte et l’historique restent jusqu’à la suppression du compte.
Une demande validée supprime le profil, l’authentification, le classement et les parties du stockage actif.
Les journaux techniques et sauvegardes éventuelles suivent les durées de conservation de l’hébergeur.
Pour toute question, utilise le contact ci-dessous.</p>
<a class="action" href="/account/delete?lang=fr">Supprimer mon compte</a>"""
    else:
        body = f"""<p>{owner} provides SnapJolt, a three-game camera arcade. This page explains how the
service uses your information.</p>
<h2>Account and scores</h2><p>Firebase Authentication handles your email and password.
Cloud Firestore stores your first and last names, email, nickname, avatar, game records,
badges and scores. Other signed-in players see your nickname, avatar, total points and game
count. Your real name and email stay private.</p>
<h2>Camera photos</h2><p>The camera is used during play. Pressing the shutter sends a compressed
photo without metadata to the server. The models look for gestures and objects and do not identify
people. The photo is used to verify a turn and show a temporary preview. The server keeps no photo
archive and does not train models on your images. A paused game retains the recognition results
needed to resume it.</p>
<p>MediaPipe runs on the SnapJolt server. It may send Google usage and performance metrics such
as inference counts, media type and server hardware characteristics. These metrics exclude your photos.
See the <a href="https://developers.google.com/edge/mediapipe/legal/tos">MediaPipe terms</a>.</p>
<h2>Service operation and retention</h2><p>SnapJolt uses Google Firebase and server hosting to
process requests. These providers may process technical data such as IP addresses, sign-in
identifiers and operational logs. SnapJolt includes no ads or advertising trackers and does not sell
your data. Your preferences stay on this device. Local notifications are optional. You can revoke
permissions in your device settings. If you choose to share a score card, it contains the game and
your result without your name or camera photos. The destination you select has its own privacy practices.</p>
<h2>Deletion</h2><p>Account data and history are kept until you delete the account.
A verified request removes your profile, sign-in account, leaderboard entry and game data from
active storage. Technical logs and any backups follow the hosting provider’s retention schedules.
Contact us below with any questions.</p>
<a class="action" href="/account/delete">Delete my account</a>"""
    return page("Confidentialité" if french else "Privacy policy", body, config, french)


@router.get("/account/delete")
def account_deletion(lang: str = "en"):
    config = settings()
    french = lang == "fr"

    def tr(en, fr):
        return fr if french else en

    base = html.escape(config["auth_url"], quote=True)
    key = html.escape(config["api_key"], quote=True)
    body = f"""<p>{
        tr(
            "Delete your SnapJolt sign-in, profile, saved game, badges, history and leaderboard entry. This is permanent.",
            "Supprime ton accès SnapJolt, ton profil, ta partie en cours, tes badges, ton historique et ton classement. Cette action est définitive.",
        )
    }</p>
<p>{
        tr(
            "Verify your account below or use Profile → Settings → Delete account in the app.",
            "Vérifie ton compte ici ou utilise Profil → Réglages → Supprimer le compte dans l’application.",
        )
    }</p>
<section id="panel" data-auth="{base}" data-key="{key}">
<label for="email">E-mail</label>
<input id="email" type="email" autocomplete="username" required maxlength="254">
<label for="pass">{tr("Password", "Mot de passe")}</label>
<input type="password" id="pass" autocomplete="current-password" required>
<button class="text" id="reset" type="button">{
        tr("Send password reset link", "Recevoir un lien de réinitialisation")
    }</button>
<label class="check"><input type="checkbox" id="confirm">{
        tr(
            "I understand that this cannot be undone.",
            "Je comprends que cette action est irréversible.",
        )
    }</label>
<button id="erase" type="button">{
        tr("Permanently delete account", "Supprimer définitivement le compte")
    }</button>
</section>
<noscript>{
        tr(
            "Enable JavaScript or contact support below.",
            "Active JavaScript ou utilise le contact ci-dessous.",
        )
    }</noscript>
<p role="status" id="message"></p>
<a href="/privacy?lang={tr("en", "fr")}">{tr("Privacy policy", "Confidentialité")}</a>"""
    return page(tr("Delete your account", "Supprimer ton compte"), body, config, french, True)


@router.get("/account/style.css")
def style():
    return FileResponse(STATIC / "style.css", media_type="text/css")


@router.get("/account/action.js")
def javascript():
    return FileResponse(STATIC / "action.js", media_type="application/javascript")
