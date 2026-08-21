// Volume por aplicativo, dentro do painel.
//
// Antes isto era um botão que abria o pavucontrol. A informação já estava
// disponível — `Pipewire.nodes.values` traz os streams de aplicativo e
// `PwNode.properties` traz o nome do app, de forma reativa.
//
// DUAS ARMADILHAS QUE MOLDARAM O FILTRO
//
// A primeira é `PwNodeType`. O caminho óbvio seria `node.type &
// PwNodeType.AudioOutStream`, mas esse enum é composto por bits: qualquer nó
// que compartilhe UM bit passa no teste, e todo sink de hardware passaria.
// Usar `media.class` é literal, verificável com `pw-dump` e não depende de
// adivinhar quais bits um stream de reprodução carrega.
//
// A segunda é ovo-e-galinha: `properties` só é populado depois do nó estar
// bound, e binding vem do `PwObjectTracker`. Por isso a peneira é em dois
// estágios — `isStream` é constante e está disponível sem tracking, então
// serve para escolher os poucos candidatos que valem rastrear.

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    spacing: 8

    // Estágio 1: peneira barata, sem tracking.
    readonly property var candidatos: {
        const out = [];
        for (const n of Pipewire.nodes.values)
            if (n.isStream && n.audio) out.push(n);
        return out;
    }

    // Estágio 2: rastrear os candidatos popula `properties`. Rastrear alguns
    // streams de entrada a mais por alguns milissegundos é irrelevante perto de
    // errar o filtro.
    PwObjectTracker { objects: root.candidatos }

    // Estágio 3: agora `media.class` existe e o filtro é literal.
    readonly property var streams: {
        const out = [];
        for (const n of root.candidatos) {
            const p = n.properties || {};
            if (p["media.class"] === "Stream/Output/Audio") out.push(n);
        }
        return out;
    }

    function rotuloDe(n) {
        const p = n.properties || {};
        return p["application.name"] || n.description
               || p["application.process.binary"] || n.name || "?";
    }

    function iconeDe(n) {
        const p = n.properties || {};
        const nome = p["application.icon-name"] || p["application.process.binary"] || "";
        return nome ? Quickshell.iconPath(nome, true) : "";
    }

    // Repeater em vez de ListView, deliberadamente.
    //
    // Um ListView exige altura explícita (não se dimensiona pelo conteúdo) e
    // não dimensiona o delegate pela altura implícita dele. Isso rendeu três
    // rodadas de painel cortado: o mixer reportava 68px de altura com dois
    // streams dentro, o ColumnLayout acima somava esse 68, e o popup nascia
    // curto. Um Repeater dentro de ColumnLayout propaga altura naturalmente e
    // a classe inteira de bug desaparece.
    //
    // O custo é não haver rolagem interna — mas o painel tem teto de 560px e o
    // número de aplicativos com som aberto ao mesmo tempo é pequeno por
    // natureza. Se um dia não for, o lugar de resolver é o teto do painel.
    Repeater {
        model: root.streams

        delegate: VolumeRow {
            required property var modelData
            Layout.fillWidth: true
            node: modelData
            label: root.rotuloDe(modelData)
            iconSource: root.iconeDe(modelData)
        }
    }

    // Lista vazia precisa dizer POR QUE está vazia. Sem a segunda linha, ela
    // lê como componente quebrado — a pessoa não tem como saber que o mixer só
    // mostra quem está com som aberto agora.
    ColumnLayout {
        visible: root.streams.length === 0
        Layout.fillWidth: true
        Layout.preferredHeight: visible ? implicitHeight : 0
        spacing: 2

        Text {
            text: "nada tocando agora"
            color: Theme.fgDim
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontSize - 1
        }
        Text {
            Layout.fillWidth: true
            text: "só aparece aqui o aplicativo que está com som aberto neste momento"
            color: Theme.fgFaint
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontSize - 3
            wrapMode: Text.WordWrap
        }
    }
}
