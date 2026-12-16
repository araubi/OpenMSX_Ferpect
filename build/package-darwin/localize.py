#!/usr/bin/env python3
"""FERPECT: writes the texts of the native macOS interface.

  python3 build/package-darwin/localize.py

Writes build/package-darwin/es.lproj/Localizable.strings (and an empty
en.lproj one: the English texts are the keys) from the table below, and
lists the texts of src/imgui/ImGuiManager.cc (buildNativeMenu) that have no
translation yet. The files are property lists in XML, which macOS accepts
for .strings files and which can't be written wrong by hand.
"""
import os
import plistlib
import re
import sys

ES = {
    # application menu
    "openMSX": "openMSX",
    "About openMSX": "Acerca de openMSX",
    "Services": "Servicios",
    "Hide openMSX": "Ocultar openMSX",
    "Hide Others": "Ocultar otros",
    "Show All": "Mostrar todo",
    "Quit openMSX": "Salir de openMSX",
    # File
    "File": "Archivo",
    "Open...": "Abrir…",
    "Open a cartridge, disk, cassette or other file": "Abrir un cartucho, disco, cinta u otro archivo",
    "Cartridge Slot": "Ranura de cartucho",
    "Disk Drive": "Unidad de disco",
    "Cassette": "Cinta",
    "Insert...": "Insertar…",
    "Insert a cartridge": "Insertar un cartucho",
    "Insert a disk": "Insertar un disco",
    "Insert a cassette": "Insertar una cinta",
    "Eject": "Expulsar",
    "Rewind": "Rebobinar",
    "More Options...": "Más opciones…",
    "Tape Deck...": "Reproductor de cintas…",
    "Quick Load State": "Cargar estado rápido",
    "Quick Save State": "Guardar estado rápido",
    "Load State...": "Cargar estado…",
    "Load a saved state": "Cargar un estado guardado",
    "Save Screenshot": "Guardar captura de pantalla",
    "Screenshot Options...": "Opciones de captura de pantalla…",
    "Record Audio/Video...": "Grabar audio y vídeo…",
    "Close": "Cerrar",
    # Edit
    "Edit": "Edición",
    "Copy Screen Text": "Copiar el texto de la pantalla",
    "Paste into the MSX": "Pegar en el MSX",
    # Machine
    "Machine": "Máquina",
    "Pause": "Pausa",
    "Reset": "Reiniciar",
    "Power": "Encendido",
    "Full Speed": "Velocidad máxima",
    "Fast Forward": "Avance rápido",
    "Full Speed When Loading": "Velocidad máxima al cargar",
    "Select MSX Machine...": "Elegir máquina MSX…",
    "Test MSX Hardware...": "Probar el hardware MSX…",
    "Reverse Bar": "Barra de rebobinado",
    # View
    "View": "Visualización",
    "Full Screen": "Pantalla completa",
    "Normal Size (x1)": "Tamaño normal (x1)",
    "Double Size (x2)": "Tamaño doble (x2)",
    "Triple Size (x3)": "Tamaño triple (x3)",
    "Quadruple Size (x4)": "Tamaño cuádruple (x4)",
    "PAL TV Proportions": "Proporción de televisor PAL",
    "Full Stretch": "Estirar a toda la pantalla",
    "Deinterlace": "Desentrelazar",
    "Deflicker": "Quitar parpadeo",
    "VSync": "Sincronía vertical",
    "Status Bar": "Barra de estado",
    "Tool Windows as Mac Windows": "Ventanas de herramientas como ventanas de Mac",
    "openMSX Menu Bar in the Window": "Barra de menús de openMSX en la ventana",
    # Settings
    "Settings": "Ajustes",
    "Mute": "Silenciar",
    "Sound Chip Settings...": "Ajustes de los chips de sonido…",
    "Grab Input": "Capturar el ratón y el teclado",
    "Configure MSX Joysticks...": "Configurar los joysticks MSX…",
    "Edit Shortcuts...": "Editar los atajos…",
    "Select Font...": "Elegir tipo de letra…",
    "Configure OSD Icons...": "Configurar los iconos en pantalla…",
    "Configure Messages...": "Configurar los mensajes…",
    "Menu Language": "Idioma de los menús",
    "Appearance": "Apariencia",
    "Light": "Claro",
    "Dark": "Oscuro",
    "System Default": "Por defecto (el del sistema)",
    "English": "Inglés",
    "Spanish": "Castellano",
    # Tools
    "Tools": "Herramientas",
    "Console": "Consola",
    "Virtual Keyboard": "Teclado virtual",
    "Message Log": "Registro de mensajes",
    "Disk Manipulator": "Manipulador de discos",
    "Trainer Selector": "Selector de trucos",
    "Cheat Finder": "Buscador de trucos",
    "SCC Viewer": "Visor de SCC",
    "MSX-Music Viewer": "Visor de MSX-Music",
    "Audio Channel Viewer": "Visor de canales de audio",
    "Plotter Viewer": "Visor del plotter",
    "Slot Map": "Mapa de slots",
    "I/O Ports": "Puertos de E/S",
    # Debugger
    "Debugger": "Depurador",
    "Tool Bar": "Barra de herramientas",
    "Disassembly": "Desensamblado",
    "CPU Registers": "Registros de la CPU",
    "CPU Flags": "Indicadores de la CPU",
    "Slots": "Slots",
    "Stack": "Pila",
    "Memory": "Memoria",
    "Breakpoints": "Puntos de ruptura",
    "Symbol Manager": "Gestor de símbolos",
    "Watch Expression": "Expresiones vigiladas",
    "Probe/Trace Viewer": "Visor de sondas y trazas",
    "VDP Bitmap Viewer": "Visor de mapa de bits del VDP",
    "VDP Tile Viewer": "Visor de patrones del VDP",
    "VDP Sprite Viewer": "Visor de sprites del VDP",
    "Raster Beam Viewer": "Visor del haz de barrido",
    "VDP Register Viewer": "Visor de registros del VDP",
    "Palette Editor": "Editor de paleta",
    # Window
    "Window": "Ventana",
    "Minimize": "Minimizar",
    "Zoom": "Zoom",
    "Bring All to Front": "Traer todo al frente",
    # Help
    "Help": "Ayuda",
    "FAQ": "Preguntas frecuentes",
    "Setup Guide": "Guía de instalación",
    "User Manual": "Manual de uso",
    "About openMSX (credits)": "Acerca de openMSX (créditos)",

    # alerts (the ImGui modal windows, as standard alerts)
    "OK": "Aceptar",
    "Cancel": "Cancelar",
    "Configure...": "Configurar…",
    "Error": "Error",
    "Warning": "Aviso",
    "Message": "Mensaje",
    "Confirm": "Confirmar",
    "Confirm delete": "Confirmar borrado",
    "Confirm overwrite": "Confirmar sobrescritura",
    "Confirm power cycle": "Confirmar apagado y encendido",
    "Switching hard disk image requires a power cycle of the MSX.\nAre you sure you want to proceed?":
        "Para cambiar la imagen de disco duro hay que apagar y encender el MSX.\n¿Quieres continuar?",
    "Overwrite setup with name '%@'?": "¿Sobrescribir la configuración «%@»?",
    "Overwrite save state with name '%@'?": "¿Sobrescribir el estado guardado «%@»?",
    "Overwrite replay with name '%@'?": "¿Sobrescribir la repetición «%@»?",
    "Overwrite screenshot with name '%@'?": "¿Sobrescribir la captura «%@»?",
    "Overwrite recording with name '%@'?": "¿Sobrescribir la grabación «%@»?",
    "Overwrite MIDI file '%@'?": "¿Sobrescribir el archivo MIDI «%@»?",
    "Rename": "Renombrar",
    "New name for:": "Nombre nuevo para:",
    "Create": "Crear",
    "Create new MSX directory": "Crear directorio en el MSX",
    "Create new host directory": "Crear carpeta en el Mac",
    "Create new directory in:": "Crear directorio en:",
    "Confirm overwrite?": "¿Confirmar sobrescritura?",
    "Preserve": "Conservar",
    "Overwrite": "Sobrescribir",
    "These files already exist and will be overwritten": "Estos archivos ya existen y se sobrescribirán",
    "These directories already exist and will be overwritten": "Estos directorios ya existen y se sobrescribirán",
    "These host entries will map to the same MSX entry": "Estos elementos del Mac corresponden a la misma entrada del MSX",

    # look and tabs of the tool windows
    "Mac Look in Tool Windows": "Aspecto de Mac en las ventanas de herramientas",
    "Merge Tool Windows into Tabs": "Agrupar las ventanas de herramientas en pestañas",
    "Separate Tool Windows": "Separar las ventanas de herramientas",

    # titles of the tool windows
    "Breakpoints": "Puntos de ruptura",
    "Cheat Finder": "Buscador de trucos",
    "Console": "Consola",
    "Debugger tool bar": "Barra del depurador",
    "Slots": "Ranuras",
    "stack": "Pila",
    "CPU registers": "Registros de la CPU",
    "CPU flags": "Banderas de la CPU",
    "Disassembly": "Desensamblado",
    "Disk Manipulator": "Gestor de discos",
    "Dear ImGui User Guide": "Guía de uso de Dear ImGui",
    "I/O ports": "Puertos de E/S",
    "Virtual keyboard": "Teclado virtual",
    "Quick Setup Editor": "Editor de configuraciones rápidas",
    "Select MSX machine": "Elegir máquina MSX",
    "Test MSX hardware": "Probar el hardware MSX",
    "Disk Drive": "Unidad de disco",
    "Cartridge Slot": "Ranura de cartucho",
    "Tape Deck": "Reproductor de cinta",
    "Message Log": "Registro de mensajes",
    "Configure messages": "Configurar mensajes",
    "MSX Music Viewer": "Visor de MSX-MUSIC",
    "Configure Icons": "Configurar iconos",
    "Palette editor": "Editor de paleta",
    "Plotter viewer": "Visor del plotter",
    "Raster beam viewer": "Visor del haz de barrido",
    "Raster beam - configure traces": "Haz de barrido: configurar trazas",
    "SCC Viewer": "Visor de SCC",
    "Configure MSX joysticks": "Configurar joysticks del MSX",
    "Calibrate joysticks": "Calibrar joysticks",
    "Select font": "Elegir tipo de letra",
    "Edit shortcut": "Editar atajo",
    "Edit shortcuts": "Editar atajos",
    "Slot map": "Mapa de ranuras",
    "Sound chip settings": "Ajustes de los chips de sonido",
    "Symbol Manager": "Gestor de símbolos",
    "Capture screenshot": "Capturar pantalla",
    "Record": "Grabar",
    "Record MIDI": "Grabar MIDI",
    "Probe/Trace Viewer": "Visor de sondas y trazas",
    "Select probes and traces": "Elegir sondas y trazas",
    "Trace Viewer Help": "Ayuda del visor de trazas",
    "Trainer Selector": "Selector de trainers",
    "VDP registers": "Registros del VDP",
    "Watch expression": "Expresiones vigiladas",
    "Audio channel viewer": "Visor de canales de sonido",
    "Bitmap viewer": "Visor de mapa de bits",
    "Tile viewer": "Visor de patrones",
    "Sprite viewer": "Visor de sprites",
    "V9990 bitmap viewer": "Visor de mapa de bits del V9990",
    "V9990 registers": "Registros del V9990",
    "V9990 sprite viewer": "Visor de sprites del V9990",
    "V9990 tile viewer": "Visor de patrones del V9990",
    "SMS VDP registers": "Registros del VDP de SMS",
    "SMS VDP sprite viewer": "Visor de sprites del VDP de SMS",
    "SMS VDP tile viewer": "Visor de patrones del VDP de SMS",
    "memory": "Memoria",
}

here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
from localize_ui import ES_UI  # texts inside the tool windows
root = os.path.dirname(os.path.dirname(here))

src = open(os.path.join(root, 'src', 'imgui', 'ImGuiManager.cc'), encoding='utf-8').read()
src = src[src.index('ImGuiManager::buildNativeMenu()'):]
found = set(re.findall(
    r'\b(?:item|command|toggle|setting|submenu|open|manual|T|tr|nativeTr)\(\s*"((?:[^"\\]|\\.)*)"', src))
found |= set(re.findall(r'\bstandard\(\s*S::\w+,\s*"((?:[^"\\]|\\.)*)"', src))
found |= set(re.findall(r'"([^"]*Size \(x\d\))"', src))
found |= {"System Default", "English", "Spanish", "Light", "Dark"}

for lang, table in (('es', {**ES_UI, **ES}), ('en', {})):
    d = os.path.join(here, lang + '.lproj')
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, 'Localizable.strings'), 'wb') as f:
        plistlib.dump(dict(sorted(table.items())), f, fmt=plistlib.FMT_XML)

missing = sorted(found - set(ES))
for k in missing:
    print('without translation:', k)
unused = sorted(set(ES) - found)
for k in unused:
    print('not in the source:', k)
print(len(found), 'menu texts,', len(missing), 'without translation;', len({**ES_UI, **ES}), 'texts in all')
