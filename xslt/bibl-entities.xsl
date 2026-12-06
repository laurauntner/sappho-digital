<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="2.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns="http://www.w3.org/1999/xhtml"
    xmlns:ecrm="http://erlangen-crm.org/current/"
    xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
    xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema#" xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:local="xyz" xmlns:owl="http://www.w3.org/2002/07/owl#"
    xmlns:intro="https://w3id.org/lso/intro/"
    xmlns:lrmoo="http://iflastandards.info/ns/lrm/lrmoo/" xmlns:i18n="urn:sappho-digital:i18n"
    exclude-result-prefixes="tei i18n">

    <xsl:import href="./partials/html_navbar.xsl"/>
    <xsl:import href="./partials/html_head.xsl"/>
    <xsl:import href="./partials/html_footer.xsl"/>

    <xsl:variable name="works" select="doc('../data/rdf/works.rdf')"/>
    <xsl:variable name="receptionEntities" select="doc('../data/rdf/sappho-reception.rdf')"/>

    <xsl:variable name="doc" select="/*"/>

    <xsl:output method="xhtml" encoding="UTF-8" indent="yes"/>

    <xsl:key name="by-about" match="*[@rdf:about]" use="@rdf:about"/>

    <!-- helper function for labels -->
    <xsl:function name="local:get-label" as="xs:string">
        <xsl:param name="uri" as="xs:string"/>
        <xsl:variable name="entity" select="key('by-about', $uri, $receptionEntities)"/>
        <xsl:variable name="raw" select="
                normalize-space((
                $entity/rdfs:label[@xml:lang = $lang],
                $entity/rdfs:label[@xml:lang = (if ($lang = 'en') then 'de' else 'en')],
                $entity/rdfs:label,
                $entity/@rdf:about)[1])"/>
        <xsl:variable name="canon-phrase"
            select="if ($lang = 'en') then 'Intertextual relation between ' else 'Intertextuelle Beziehung zwischen '"/>
        <xsl:variable name="t1"
            select="replace($raw, '^\s*intertextuelle\s+relation\s+zwischen\s+', $canon-phrase, 'i')"/>
        <xsl:variable name="t2"
            select="replace($t1, '^\s*intertextual\s+relation(ship)?\s+between\s+', $canon-phrase, 'i')"/>
        <xsl:variable name="t3"
            select="
                if ($lang = 'en') then
                    replace($t2, '\s+und\s+', ' and ')
                else
                    replace($t2, '\s+and\s+', ' und ')"/>
        <xsl:variable name="t4"
            select="replace($t3, '^(Expression\s+of|Expression\s+von)\s+', '', 'i')"/>
        <xsl:variable name="t5" select="replace($t4, '»\s*(Fragment[^«»]*Voigt)\s*«', '$1', 'i')"/>
        <xsl:variable name="t6"
            select="replace($t5, '^\s*(Motif|Motiv|Topic|Thema|Plot|Stoff|Textpassage|Character|Figur)\s*:\s*', '', 'i')"/>
        <xsl:variable name="t7"
            select="replace($t6, '\s*\((place|Ort|person|Person|work|Werk|character|Figur|topos|Topos|motif|Motiv|topic|Thema|plot|Stoff)\)\s*', '', 'i')"/>
        <xsl:variable name="t8"
            select="replace($t7, '^(Reference\s+to|Referenz\s+auf)\s+', '', 'i')"/>
        <xsl:variable name="t9" select="replace($t8, '^(Passage\s+from|Passage\s+aus)\s+', '', 'i')"/>
        <xsl:sequence select="normalize-space($t9)"/>
    </xsl:function>

    <!-- get features -->
    <xsl:function name="local:get-connected-features" as="element()*">
        <xsl:param name="work-id" as="xs:string"/>
        <xsl:param name="feature-type" as="xs:string"/>

        <xsl:variable name="work-uri"
            select="concat('https://sappho-digital.com/expression/', $work-id)"/>

        <xsl:variable name="relations" select="
                $receptionEntities//intro:INT31_IntertextualRelation[
                local:side-iris(., 'R13_hasReferringEntity') = $work-uri or
                local:side-iris(., 'R12_hasReferredToEntity') = $work-uri
                ]"/>

        <!-- work_ref features whose actualization shows they refer back to this very work -->
        <xsl:variable name="self-referencing-work-features" select="
                if ($feature-type = 'work') then
                    distinct-values(
                    $receptionEntities//intro:INT2_ActualizationOfFeature[
                    ecrm:P67_refers_to/@rdf:resource = $work-uri
                    ]/intro:R17_actualizesFeature/@rdf:resource
                    )
                else
                    ()"/>

        <xsl:variable name="feature-uris" select="
                if ($feature-type = 'motif') then
                    distinct-values($relations/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/motif/')])
                else
                    if ($feature-type = 'topic') then
                        distinct-values($relations/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/topic/')])
                    else
                        if ($feature-type = 'plot') then
                            distinct-values($relations/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/plot/')])
                        else
                            if ($feature-type = 'person') then
                                distinct-values(
                                $relations/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[
                                matches(., '/feature/person_ref/') or matches(., '/feature/character/')
                                ]
                                )
                            else
                                if ($feature-type = 'place') then
                                    distinct-values($relations/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/place_ref/')])
                                else
                                    if ($feature-type = 'work') then
                                        distinct-values($relations/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[
                                        (matches(., '/feature/work_ref/') or matches(., '/actualization/work_ref/'))
                                        and not(. = $self-referencing-work-features)
                                        ])
                                    else
                                        if ($feature-type = 'topos') then
                                            distinct-values($relations/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/topos/')])
                                        else
                                            if ($feature-type = 'workpassage') then
                                                distinct-values(
                                                $relations/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[
                                                matches(., '/textpassage/') and not(matches(., '/textpassage/phrase_'))
                                                and not(local:passage-targets(.) = $work-uri)
                                                ]
                                                )
                                            else
                                                if ($feature-type = 'phrase') then
                                                    distinct-values($relations/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/textpassage/phrase_')])
                                                else
                                                    ()
                "/>

        <xsl:for-each select="$feature-uris">
            <feature xmlns="" uri="{.}" label="{local:get-label(.)}"/>
        </xsl:for-each>
    </xsl:function>

    <!-- get labels -->
    <xsl:function name="local:get-work-label" as="xs:string">
        <xsl:param name="expr-uri" as="xs:string"/>

        <xsl:variable name="id" select="tokenize($expr-uri, '/')[last()]"/>
        <xsl:variable name="ts-uri"
            select="concat('https://sappho-digital.com/title_string/expression/', $id)"/>

        <xsl:variable name="title-uri"
            select="concat('https://sappho-digital.com/title/expression/', $id)"/>
        <xsl:variable name="label" select="
                string((
                key('by-about', $title-uri, $works)/rdfs:label[@xml:lang = $lang],
                key('by-about', $title-uri, $receptionEntities)/rdfs:label[@xml:lang = $lang],
                key('by-about', $ts-uri, $works)/rdfs:label[@xml:lang = $lang],
                key('by-about', $ts-uri, $works)/rdfs:label,
                key('by-about', $expr-uri, $works)/rdfs:label[@xml:lang = $lang],
                key('by-about', $expr-uri, $works)/rdfs:label,
                key('by-about', $ts-uri, $receptionEntities)/rdfs:label[@xml:lang = $lang],
                key('by-about', $ts-uri, $receptionEntities)/rdfs:label,
                key('by-about', $expr-uri, $receptionEntities)/rdfs:label[@xml:lang = $lang],
                key('by-about', $expr-uri, $receptionEntities)/rdfs:label,
                $expr-uri
                )[1])"/>

        <xsl:variable name="t1"
            select="normalize-space(replace($label, '^(Expression\s+of|Expression\s+von)\s+', '', 'i'))"/>
        <xsl:variable name="t2"
            select="normalize-space(replace($t1, '^(Expression\s+creation\s+of|Expressionserstellung\s+von)\s+', '', 'i'))"/>
        <xsl:sequence select="
                if ($t2 != '') then
                    $t2
                else
                    $label"/>
    </xsl:function>

    <!-- IRI -->
    <xsl:function name="local:iri-id" as="xs:string">
        <xsl:param name="iri" as="xs:string?"/>
        <xsl:variable name="s" select="string($iri)"/>
        <xsl:variable name="base" select="substring-before(concat($s, '#'), '#')"/>
        <xsl:sequence select="string(tokenize($base, '/')[last()])"/>
    </xsl:function>

    <xsl:function name="local:side-iris" as="xs:string*">
        <xsl:param name="rel" as="element(intro:INT31_IntertextualRelation)"/>
        <xsl:param name="prop" as="xs:string"/>
        <!-- 'R13_hasReferringEntity' oder 'R12_hasReferredToEntity' -->

        <xsl:variable name="side" select="$rel/*[local-name() = $prop][1]"/>

        <xsl:sequence select="
                (
                string($side/@rdf:resource),
                for $e in $side//lrmoo:F2_Expression
                return
                    string($e/@rdf:about)
                )[normalize-space(.) != '']"/>
    </xsl:function>


    <!-- number of shared phenomena of one relation (same logic as u:common-uris in reception-entities.xsl) -->
    <xsl:function name="local:common-count" as="xs:integer">
        <xsl:param name="rel" as="element(intro:INT31_IntertextualRelation)"/>
        <xsl:variable name="sim" select="$rel/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)"/>
        <xsl:variable name="phr" select="$rel/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)"/>
        <xsl:sequence select="
                count(distinct-values((
                data($sim[matches(., '/feature/person_ref/')]),
                data($sim[matches(., '/feature/character/')]),
                data($sim[matches(., '/feature/place_ref/')]),
                data($sim[matches(., '/feature/work_ref/') or matches(., '/actualization/work_ref/')]),
                data($sim[matches(., '/feature/topos/')]),
                data($phr[matches(., '/textpassage/')]),
                data($sim[matches(., '/feature/motif/')]),
                data($sim[matches(., '/feature/topic/')]),
                data($sim[matches(., '/feature/plot/')])
                )))"/>
    </xsl:function>

    <!-- weight of the connection between two works: shared phenomena summed over all their relations -->
    <xsl:function name="local:partner-weight" as="xs:integer">
        <xsl:param name="rels" as="element(intro:INT31_IntertextualRelation)*"/>
        <xsl:param name="partner-uri" as="xs:string"/>
        <xsl:sequence select="
                xs:integer(sum(
                for $r in $rels[string(local:side-iris(., 'R13_hasReferringEntity')[1]) = $partner-uri
                or string(local:side-iris(., 'R12_hasReferredToEntity')[1]) = $partner-uri]
                return local:common-count($r)))"/>
    </xsl:function>

    <!-- targets of a work reference feature/actualization -->
    <xsl:function name="local:workref-targets" as="xs:string*">
        <xsl:param name="uri" as="xs:string"/>
        <xsl:variable name="acts" as="xs:string*" select="
                if (contains($uri, '/actualization/work_ref/')) then
                    $uri
                else
                    key('by-about', $uri, $receptionEntities)/intro:R17i_featureActualizedIn/@rdf:resource"/>
        <xsl:sequence select="
                for $a in $acts
                return
                    key('by-about', $a, $receptionEntities)/ecrm:P67_refers_to/@rdf:resource/string(.)"/>
    </xsl:function>

    <!-- works a text passage quotes (via its work_ref actualizations) -->
    <xsl:function name="local:passage-targets" as="xs:string*">
        <xsl:param name="tp" as="xs:string"/>
        <xsl:sequence select="
                for $a in key('by-about', $tp, $receptionEntities)/intro:R18_showsActualization/@rdf:resource
                return
                    key('by-about', $a, $receptionEntities)/ecrm:P67_refers_to/@rdf:resource/string(.)"/>
    </xsl:function>

    <!-- shared phenomena (URIs) of one kind across the given relations -->
    <xsl:function name="local:commons" as="xs:string*">
        <xsl:param name="rels" as="element(intro:INT31_IntertextualRelation)*"/>
        <xsl:param name="kind" as="xs:string"/>
        <xsl:param name="exclude-ids" as="xs:string*"/>
        <xsl:variable name="sim" select="$rels/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)/string(.)"/>
        <xsl:variable name="phr" select="$rels/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)/string(.)"/>
        <xsl:sequence select="
                distinct-values(
                if ($kind = 'work') then
                    $sim[matches(., '/feature/work_ref/') or matches(., '/actualization/work_ref/')]
                    [not(matches(., 'sappho-?work', 'i'))]
                    [not(some $t in local:workref-targets(.) satisfies local:iri-id($t) = $exclude-ids)]
                else
                    if ($kind = 'work-direct') then
                        $sim[matches(., '/feature/work_ref/') or matches(., '/actualization/work_ref/')]
                        [some $t in local:workref-targets(.) satisfies local:iri-id($t) = $exclude-ids]
                    else
                        if ($kind = 'workpassage') then
                            $phr[matches(., '/textpassage/')]
                            [not(some $t in local:passage-targets(.) satisfies local:iri-id($t) = $exclude-ids)]
                        else
                            if ($kind = 'workpassage-direct') then
                                $phr[matches(., '/textpassage/')]
                                [some $t in local:passage-targets(.) satisfies local:iri-id($t) = $exclude-ids]
                            else
                                $sim[matches(., concat('/feature/', $kind, '/'))]
                )"/>
    </xsl:function>

    <!-- composition of the relation(s) between this work and one partner -->
    <xsl:template name="render-relation-composition">
        <xsl:param name="rels" as="element(intro:INT31_IntertextualRelation)*"/>
        <xsl:param name="partner-uri" as="xs:string"/>
        <xsl:param name="this-uri" as="xs:string"/>

        <xsl:variable name="exclude-ids"
            select="(local:iri-id($partner-uri), local:iri-id($this-uri))"/>
        <xsl:variable name="kinds">
            <k xmlns="" n="motif" sg="Gemeinsames Motiv:" pl="Gemeinsame Motive:"/>
            <k xmlns="" n="topic" sg="Gemeinsames Thema:" pl="Gemeinsame Themen:"/>
            <k xmlns="" n="plot" sg="Gemeinsamer Stoff:" pl="Gemeinsame Stoffe:"/>
            <k xmlns="" n="person_ref" sg="Gemeinsame Personenreferenz:" pl="Gemeinsame Personenreferenzen:"/>
            <k xmlns="" n="character" sg="Gemeinsame Figur:" pl="Gemeinsame Figuren:"/>
            <k xmlns="" n="place_ref" sg="Gemeinsame Ortsreferenz:" pl="Gemeinsame Ortsreferenzen:"/>
            <k xmlns="" n="work" sg="Gemeinsame Werkreferenz:" pl="Gemeinsame Werkreferenzen:"/>
            <k xmlns="" n="work-direct" sg="Werkreferenz:" pl="Werkreferenzen:"/>
            <k xmlns="" n="workpassage" sg="Gemeinsames Zitat:" pl="Gemeinsame Zitate:"/>
            <k xmlns="" n="workpassage-direct" sg="Zitat:" pl="Zitate:"/>
            <k xmlns="" n="topos" sg="Gemeinsamer Topos:" pl="Gemeinsame Topoi:"/>
        </xsl:variable>

        <xsl:for-each select="$kinds/k">
            <xsl:variable name="items" select="local:commons($rels, string(@n), $exclude-ids)"/>
            <xsl:if test="exists($items)">
                <div class="smaller-text">
                    <strong><xsl:value-of select="
                                i18n:t(if (count($items) = 1) then
                                    string(@sg)
                                else
                                    string(@pl))"/></strong>
                    <xsl:text> </xsl:text>
                    <xsl:for-each select="$items">
                        <xsl:sort select="lower-case(local:get-label(.))"/>
                        <xsl:value-of select="local:get-label(.)"/>
                        <xsl:if test="position() != last()">, </xsl:if>
                    </xsl:for-each>
                </div>
            </xsl:if>
        </xsl:for-each>
    </xsl:template>

    <xsl:template name="render-connected-features">
        <xsl:param name="work-id" as="xs:string"/>

        <xsl:variable name="motifs" select="local:get-connected-features($work-id, 'motif')"/>
        <xsl:variable name="topics" select="local:get-connected-features($work-id, 'topic')"/>
        <xsl:variable name="plots" select="local:get-connected-features($work-id, 'plot')"/>
        <xsl:variable name="topoi" select="local:get-connected-features($work-id, 'topos')"/>
        <xsl:variable name="personsRaw" select="local:get-connected-features($work-id, 'person')"/>

        <xsl:variable name="persons" as="element(feature)*">
            <xsl:for-each-group select="$personsRaw" group-by="local:norm-label(@label)">
                <xsl:sort select="current-grouping-key()"/>
                <xsl:sequence select="
                        (current-group()[matches(@uri, '/feature/person_ref/')],
                        current-group()[1]
                        )[1]
                        "/>
            </xsl:for-each-group>
        </xsl:variable>

        <xsl:variable name="places" select="local:get-connected-features($work-id, 'place')"/>
        <xsl:variable name="work-refs" select="local:get-connected-features($work-id, 'work')"/>
        <xsl:variable name="workpassages"
            select="local:get-connected-features($work-id, 'workpassage')"/>
        <xsl:variable name="phrases" select="local:get-connected-features($work-id, 'phrase')"/>

        <xsl:variable name="this-expr-uri"
            select="concat('https://sappho-digital.com/expression/', $work-id)"/>

        <xsl:variable name="int31" select="
                $receptionEntities//intro:INT31_IntertextualRelation[
                (local:iri-id(string(local:side-iris(., 'R13_hasReferringEntity')[1])) = $work-id
                and not(contains(string(local:side-iris(., 'R12_hasReferredToEntity')[1]), 'sappho-work')))
                or
                (local:iri-id(string(local:side-iris(., 'R12_hasReferredToEntity')[1])) = $work-id
                and not(contains(string(local:side-iris(., 'R13_hasReferringEntity')[1]), 'sappho-work')))
                ]
                "/>

        <xsl:variable name="targets" as="xs:string*" select="
                for $rel in $int31
                return
                    if (local:iri-id(string(local:side-iris($rel, 'R13_hasReferringEntity')[1])) = $work-id)
                    then
                        string(local:side-iris($rel, 'R12_hasReferredToEntity')[1])
                    else
                        if (local:iri-id(string(local:side-iris($rel, 'R12_hasReferredToEntity')[1])) = $work-id)
                        then
                            string(local:side-iris($rel, 'R13_hasReferringEntity')[1])
                        else
                            ()
                "/>

        <xsl:variable name="intertexts" as="xs:string*"
            select="distinct-values($targets[normalize-space(.) != ''])[local:partner-weight($int31, .) gt 0]"/>

        <xsl:if
            test="exists(($motifs, $topics, $plots, $topoi, $persons, $places, $work-refs, $workpassages, $phrases, $intertexts))">
            <h5 class="align-left feat-section-heading"> <xsl:value-of
                    select="i18n:t('Ergebnisse der exemplarischen Analyse')"/> <span
                    class="info-tooltip">
                    <a href="https://sappho-digital.com/{i18n:href('analyse.html')}" target="_blank"
                        class="info-icon" aria-label="{i18n:t('Zur Erläuterung der Analyse')}">ⓘ</a>
                </span>
            </h5>
            <div class="feat-groups">

                <!-- motifs -->
                <xsl:if test="exists($motifs)">
                    <div class="feat-group">
                        <span class="feat-group-label"><xsl:value-of select="i18n:t('Motive')"/></span>
                        <div class="feat-tag-list">
                            <xsl:for-each select="$motifs">
                                <xsl:sort select="lower-case(@label)"/>
                                <a href="{i18n:href('motive.html')}" class="feat-tag feat-tag--motif">
                                    <xsl:value-of select="@label"/>
                                </a>
                            </xsl:for-each>
                        </div>
                    </div>
                </xsl:if>

                <!-- topics -->
                <xsl:if test="exists($topics)">
                    <div class="feat-group">
                        <span class="feat-group-label"><xsl:value-of select="i18n:t('Themen')"/></span>
                        <div class="feat-tag-list">
                            <xsl:for-each select="$topics">
                                <xsl:sort select="lower-case(@label)"/>
                                <a href="{i18n:href('themen.html')}" class="feat-tag feat-tag--topic">
                                    <xsl:value-of select="@label"/>
                                </a>
                            </xsl:for-each>
                        </div>
                    </div>
                </xsl:if>

                <!-- plots -->
                <xsl:if test="exists($plots)">
                    <div class="feat-group">
                        <span class="feat-group-label"><xsl:value-of select="i18n:t('Stoffe')"/></span>
                        <div class="feat-tag-list">
                            <xsl:for-each select="$plots">
                                <xsl:sort select="lower-case(@label)"/>
                                <a href="{i18n:href('stoffe.html')}" class="feat-tag feat-tag--plot">
                                    <xsl:value-of select="@label"/>
                                </a>
                            </xsl:for-each>
                        </div>
                    </div>
                </xsl:if>

                <!-- topoi -->
                <xsl:if test="exists($topoi)">
                    <div class="feat-group">
                        <span class="feat-group-label"><xsl:value-of select="i18n:t('Rhetorische Topoi')"/></span>
                        <div class="feat-tag-list">
                            <xsl:for-each select="$topoi">
                                <xsl:sort select="lower-case(@label)"/>
                                <a href="{i18n:href('topoi.html')}" class="feat-tag feat-tag--topos">
                                    <xsl:value-of select="@label"/>
                                </a>
                            </xsl:for-each>
                        </div>
                    </div>
                </xsl:if>

                <!-- person references -->
                <xsl:if test="exists($persons)">
                    <div class="feat-group">
                        <span class="feat-group-label"><xsl:value-of select="i18n:t('Personenreferenzen')"/><br/>&amp;
                            <xsl:value-of select="i18n:t('Figuren')"/></span>
                        <div class="feat-tag-list">
                            <xsl:for-each select="$persons">
                                <xsl:sort select="lower-case(@label)"/>
                                <a href="{i18n:href('personen.html')}" class="feat-tag feat-tag--person">
                                    <xsl:value-of select="@label"/>
                                </a>
                            </xsl:for-each>
                        </div>
                    </div>
                </xsl:if>

                <!-- place references -->
                <xsl:if test="exists($places)">
                    <div class="feat-group">
                        <span class="feat-group-label"><xsl:value-of select="i18n:t('Ortsreferenzen')"/></span>
                        <div class="feat-tag-list">
                            <xsl:for-each select="$places">
                                <xsl:sort select="lower-case(@label)"/>
                                <a href="{i18n:href('orte.html')}" class="feat-tag feat-tag--place">
                                    <xsl:value-of select="@label"/>
                                </a>
                            </xsl:for-each>
                        </div>
                    </div>
                </xsl:if>

                <!-- work references -->
                <xsl:if test="exists($work-refs) or exists($workpassages)">
                    <div class="feat-group">
                        <span class="feat-group-label"><xsl:value-of select="i18n:t('Werkreferenzen')"/><br/>&amp;
                            <xsl:value-of select="i18n:t('Zitate')"/></span>
                        <div class="feat-tag-list">
                            <xsl:for-each select="$work-refs">
                                <xsl:sort select="lower-case(@label)"/>
                                <xsl:variable name="lbl" select="normalize-space(@label)"/>
                                <xsl:variable name="hit" select="
                                        $doc//tei:bibl[
                                        lower-case(normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1]))
                                        = lower-case($lbl)
                                        ][1]"/>
                                <a
                                    href="{if ($hit) then i18n:href(concat($hit/(@xml:id | @key), '.html')) else i18n:href('werke.html')}"
                                    class="feat-tag feat-tag--work-ref">
                                    <xsl:value-of select="$lbl"/>
                                </a>
                            </xsl:for-each>
                            <!-- passages of an already listed work would only repeat its label -->
                            <xsl:for-each select="$workpassages[not(lower-case(normalize-space(@label)) = $work-refs/lower-case(normalize-space(@label)))]">
                                <xsl:sort select="lower-case(@label)"/>
                                <a href="{i18n:href('werke.html')}" class="feat-tag feat-tag--passage">
                                    <xsl:value-of select="@label"/>
                                </a>
                            </xsl:for-each>
                        </div>
                    </div>
                </xsl:if>

                <!-- phrases -->
                <xsl:if test="exists($phrases)">
                    <div class="feat-group">
                        <span class="feat-group-label"><xsl:value-of select="i18n:t('Phrasen')"/></span>
                        <div class="feat-tag-list">
                            <xsl:for-each select="$phrases">
                                <xsl:sort select="lower-case(@label)"/>
                                <a href="{i18n:href('werke.html')}" class="feat-tag feat-tag--phrase">
                                    <xsl:value-of select="@label"/>
                                </a>
                            </xsl:for-each>
                        </div>
                    </div>
                </xsl:if>

                <!-- intertexts -->
                <xsl:if test="exists($intertexts)">
                    <div class="feat-group">
                        <span class="feat-group-label"><xsl:value-of
                                select="i18n:t('Intertextuelle')"/><br/><xsl:value-of
                                select="i18n:t('Beziehungen mit …')"/>
                            <span class="info-tooltip">
                                <a href="https://sappho-digital.com/{i18n:href('intertexte.html')}"
                                    target="_blank" class="info-icon"
                                    aria-label="{i18n:t('Zur Seite Intertextuelle Beziehungen')}">ⓘ</a>
                                <span class="tooltip-text"><xsl:value-of
                                        select="i18n:t('Sortiert nach Gewicht, d. h. nach der Zahl geteilter Phänomene. Die Zusammensetzung der Beziehungen ist hier aufgeschlüsselt und auch auf der Seite ')"
                                    /><a href="{i18n:href('intertexte.html')}"><xsl:value-of
                                            select="i18n:t('Intertextuelle Beziehungen')"
                                        /></a><xsl:value-of select="i18n:t(' einsehbar.')"/></span>
                            </span></span>
                        <div class="feat-intertext-list">
                            <xsl:for-each select="$intertexts">
                                <xsl:sort select="local:partner-weight($int31, .)"
                                    data-type="number" order="descending"/>
                                <xsl:sort select="lower-case(local:get-work-label(.))"/>
                                <xsl:variable name="partner" select="."/>
                                <xsl:variable name="weight" select="local:partner-weight($int31, $partner)"/>
                                <xsl:variable name="prels" select="
                                        $int31[string(local:side-iris(., 'R13_hasReferringEntity')[1]) = $partner
                                        or string(local:side-iris(., 'R12_hasReferredToEntity')[1]) = $partner]"/>
                                <details class="feat-intertext">
                                    <summary>
                                        <a href="{i18n:href(concat(local:iri-id($partner), '.html'))}"
                                            class="feat-tag feat-tag--intertext"
                                            onclick="event.stopPropagation()">
                                            <xsl:value-of select="local:get-work-label($partner)"/>
                                        </a>
                                        <span class="feat-intertext-count"> (<xsl:value-of select="$weight"
                                            />&#160;<xsl:value-of select="
                                                    if ($weight = 1) then
                                                        i18n:t('Gemeinsamkeit')
                                                    else
                                                        i18n:t('Gemeinsamkeiten')"/>)</span>
                                    </summary>
                                    <div class="feat-intertext-body">
                                        <xsl:call-template name="render-relation-composition">
                                            <xsl:with-param name="rels" select="$prels"/>
                                            <xsl:with-param name="partner-uri" select="$partner"/>
                                            <xsl:with-param name="this-uri" select="$this-expr-uri"/>
                                        </xsl:call-template>
                                    </div>
                                </details>
                            </xsl:for-each>
                        </div>
                    </div>
                </xsl:if>

            </div>
        </xsl:if>

    </xsl:template>

    <xsl:template match="/">
        <xsl:for-each-group select="//tei:*[@xml:id or @key]" group-by="string((@xml:id | @key)[1])">
            <xsl:variable name="id" select="current-grouping-key()"/>
            <xsl:variable name="all-refs" select="current-group()/@ref[normalize-space()]"/>
            <xsl:variable name="label">
                <xsl:choose>
                    <xsl:when test="self::tei:bibl">
                        <xsl:value-of select="
                                let $t := normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1])
                                return
                                    if ($t != '') then
                                        $t
                                    else
                                        '[??]'
                                "/>
                    </xsl:when>
                    <xsl:otherwise>
                        <xsl:value-of select="normalize-space(current-group()[1])"/>
                    </xsl:otherwise>
                </xsl:choose>
            </xsl:variable>

            <xsl:variable name="entity_description" as="xs:string">
                <xsl:choose>
                    <xsl:when test="self::tei:bibl">
                        <xsl:value-of select="concat(i18n:t('Rezeptionszeugnis in der literarischen Sappho-Rezeption: '), $label, '. ', i18n:t('Bibliographische Daten, Autor_in, Erscheinungsjahr und intertextuelle Bezüge.'))"/>
                    </xsl:when>
                    <xsl:when test="self::tei:author">
                        <xsl:value-of select="concat(i18n:t('Autor_in in der literarischen Sappho-Rezeption: '), $label, '.')"/>
                    </xsl:when>
                    <xsl:otherwise>
                        <xsl:value-of select="concat(i18n:t('Ort in der literarischen Sappho-Rezeption: '), $label, '.')"/>
                    </xsl:otherwise>
                </xsl:choose>
            </xsl:variable>
            <xsl:result-document href="../html/{i18n:href(concat($id, '.html'))}">
                <html lang="{$lang}">
                    <head>
                        <xsl:call-template name="html_head">
                            <xsl:with-param name="html_title" select="$label"/>
                            <xsl:with-param name="html_description" select="$entity_description"/>
                            <xsl:with-param name="current_page" select="i18n:href(concat($id, '.html'))"/>
                        </xsl:call-template>
                        <xsl:if
                            test="exists($all-refs) and (self::tei:author or self::tei:bibl or self::tei:pubPlace)">
                            <script src="js/bibl-entities.js" defer="defer"/>
                        </xsl:if>
                    </head>
                    <body class="page">

                        <!-- wikidata ids -->
                        <xsl:attribute name="data-wikidata">
                            <xsl:value-of select="
                                    string-join(
                                    for $r in $all-refs
                                    return
                                        substring-after($r, 'entity/'),
                                    ' '
                                    )
                                    "/>
                        </xsl:attribute>


                        <div class="hfeed site" id="page">
                            <xsl:call-template name="nav_bar">
                                <xsl:with-param name="current_page" select="i18n:href(concat($id, '.html'))"/>
                            </xsl:call-template>
                            <div class="container-fluid">
                                <div class="card">
                                    <div class="card-header">
                                        <h1>
                                            <xsl:value-of select="$label"/>
                                        </h1>
                                    </div>

                                    <div class="card-body wikidata-layout">

                                        <xsl:if
                                            test="self::tei:bibl or self::tei:author or self::tei:pubPlace">
                                            <div class="wikidata-right">

                                                <!-- work image -->
                                                <xsl:if test="self::tei:bibl">
                                                  <xsl:variable name="expr-iri"
                                                  select="concat('https://sappho-digital.com/expression/', (@xml:id | @key))"/>
                                                  <xsl:variable name="img-url" select="
                                                            string((
                                                            $works//*[@rdf:about = $expr-iri]/rdfs:seeAlso/@rdf:resource,
                                                            $works//*[@rdf:about = $expr-iri]/rdfs:seeAlso/text()
                                                            )[1])"/>
                                                  <xsl:if test="$img-url">
                                                  <a href="{@ref}" target="_blank" rel="noopener">
                                                  <img class="wikidata-thumb" src="{$img-url}"
                                                  alt="{normalize-space(tei:title[@type='text'][1])}"
                                                  />
                                                  </a>
                                                  </xsl:if>
                                                </xsl:if>

                                                <!-- author image -->
                                                <xsl:if test="self::tei:author">
                                                  <xsl:variable name="authors"
                                                  select="doc('../data/rdf/authors.rdf')"/>
                                                  <xsl:variable name="person-iri"
                                                  select="concat('https://sappho-digital.com/person/', (@xml:id | @key))"/>
                                                  <xsl:variable name="img" select="
                                                            $authors//ecrm:E36_Visual_Item[
                                                            ecrm:P138_represents/@rdf:resource = $person-iri
                                                            ][1]"/>
                                                  <xsl:variable name="img-url" select="
                                                            string((
                                                            $img/rdfs:seeAlso/@rdf:resource,
                                                            $img/rdfs:seeAlso/text()
                                                            )[1])"/>
                                                  <xsl:if test="$img-url">
                                                  <a href="{@ref}" target="_blank" rel="noopener">
                                                  <img class="wikidata-thumb" src="{$img-url}"
                                                  alt="{normalize-space(.)}"/>
                                                  </a>
                                                  </xsl:if>
                                                </xsl:if>

                                                <!-- place map -->
                                                <xsl:if test="self::tei:pubPlace and @ref">
                                                  <div id="wikidata-map-{(@xml:id | @key)}"
                                                  class="wikidata-map-container"
                                                  data-wikidata="{substring-after(@ref, 'entity/')}"
                                                  data-type="map"/>
                                                </xsl:if>

                                            </div>
                                        </xsl:if>

                                        <div class="wikidata-left">
                                            <dl class="meta-dl">
                                                <div class="meta-row">
                                                  <dt><xsl:value-of select="i18n:t('Interne ID')"/></dt>
                                                  <dd>
                                                  <xsl:value-of select="$id"/>
                                                  </dd>
                                                </div>
                                                <xsl:if test="@ref">
                                                  <div class="meta-row">
                                                  <dt>Wikidata</dt>
                                                  <dd>
                                                  <a href="{@ref}" target="_blank">
                                                  <xsl:value-of select="@ref"/>
                                                  </a>
                                                  </dd>
                                                  </div>
                                                </xsl:if>
                                            </dl>
                                            <xsl:apply-templates select="."/>

                                            <!-- add connected features for works -->
                                            <xsl:if test="self::tei:bibl">
                                                <xsl:call-template name="render-connected-features">
                                                  <xsl:with-param name="work-id" select="$id"/>
                                                </xsl:call-template>
                                            </xsl:if>
                                        </div>

                                    </div>

                                </div>
                            </div>
                            <xsl:call-template name="html_footer"/>
                        </div>
                    </body>
                </html>
            </xsl:result-document>
        </xsl:for-each-group>
    </xsl:template>

    <!-- main work -->
    <xsl:template match="self::tei:bibl">
        <dl class="meta-dl">
            <div class="meta-row">
                <dt><xsl:value-of select="i18n:t('Typ')"/></dt>
                <dd><xsl:value-of select="i18n:t('Werk')"/></dd>
            </div>

            <xsl:if test="tei:author">
                <div class="meta-row">
                    <dt><xsl:value-of select="i18n:t('Autor_in')"/></dt>
                    <dd>
                        <xsl:for-each select="tei:author">
                            <xsl:choose>
                                <xsl:when test="(@xml:id | @key)">
                                    <a href="{i18n:href(concat((@xml:id | @key), '.html'))}">
                                        <xsl:value-of select="."/>
                                    </a>
                                </xsl:when>
                                <xsl:otherwise>
                                    <xsl:value-of select="."/>
                                </xsl:otherwise>
                            </xsl:choose>
                            <xsl:if test="@ref">
                                <a href="{@ref}" target="_blank">
                                    <img src="images/wiki.png" alt="Wikidata"
                                        title="{i18n:t('Wikidata-Eintrag öffnen')}" class="icon"/>
                                </a>
                            </xsl:if>
                            <xsl:if test="position() != last()">, </xsl:if>
                        </xsl:for-each>
                    </dd>
                </div>
            </xsl:if>

            <xsl:if test="tei:note[@type = 'genre']">
                <div class="meta-row">
                    <dt><xsl:value-of select="i18n:t('Gattung')"/></dt>
                    <dd>
                        <xsl:for-each select="tei:note[@type = 'genre']">
                            <xsl:variable name="genreText" select="normalize-space(.)"/>
                            <xsl:variable name="genreLower" select="lower-case($genreText)"/>
                            <xsl:choose>
                                <xsl:when test="contains($genreLower, 'lyrik')">
                                    <a href="{i18n:href('toc-lyrik.html')}"><xsl:value-of select="i18n:t('Lyrik')"/></a>
                                </xsl:when>
                                <xsl:when test="contains($genreLower, 'prosa')">
                                    <a href="{i18n:href('toc-prosa.html')}"><xsl:value-of select="i18n:t('Prosa')"/></a>
                                </xsl:when>
                                <xsl:when test="contains($genreLower, 'drama')">
                                    <a href="{i18n:href('toc-drama.html')}"><xsl:value-of select="i18n:t('Drama')"/></a>
                                </xsl:when>
                                <xsl:otherwise>
                                    <a href="{i18n:href('toc-sonstige.html')}"><xsl:value-of select="i18n:t('Sonstige')"/></a>
                                </xsl:otherwise>
                            </xsl:choose>
                            <xsl:if test="position() != last()">, </xsl:if>
                        </xsl:for-each>
                    </dd>
                </div>
            </xsl:if>

            <xsl:if test="tei:date[@type = 'created']">
                <div class="meta-row">
                    <dt><xsl:value-of select="i18n:t('Entstehungsjahr')"/></dt>
                    <dd>
                        <xsl:value-of select="tei:date[@type = 'created']"/>
                    </dd>
                </div>
            </xsl:if>

            <xsl:if test="tei:date[@type = 'published']">
                <div class="meta-row">
                    <dt><xsl:value-of select="i18n:t('Publ.-/Aufführungsjahr')"/></dt>
                    <dd>
                        <xsl:value-of select="tei:date[@type = 'published']"/>
                    </dd>
                </div>
            </xsl:if>

            <xsl:if test="tei:pubPlace">
                <div class="meta-row">
                    <dt><xsl:value-of select="i18n:t('Publ.-/Aufführungsort')"/></dt>
                    <dd>
                        <xsl:for-each select="tei:pubPlace">
                            <xsl:choose>
                                <xsl:when test="(@xml:id | @key)">
                                    <a href="{i18n:href(concat((@xml:id | @key), '.html'))}">
                                        <xsl:value-of select="."/>
                                    </a>
                                </xsl:when>
                                <xsl:otherwise>
                                    <xsl:value-of select="."/>
                                </xsl:otherwise>
                            </xsl:choose>
                            <xsl:if test="@ref">
                                <a href="{@ref}" target="_blank">
                                    <img src="images/wiki.png" alt="Wikidata"
                                        title="{i18n:t('Wikidata-Eintrag öffnen')}" class="icon"/>
                                </a>
                            </xsl:if>
                            <xsl:if test="position() != last()">, </xsl:if>
                        </xsl:for-each>
                    </dd>
                </div>
            </xsl:if>

            <xsl:if test="tei:publisher">
                <div class="meta-row">
                    <dt><xsl:value-of select="i18n:t('Verlag/Druckerei')"/></dt>
                    <dd>
                        <xsl:for-each select="tei:publisher">
                            <xsl:choose>
                                <xsl:when test="(@xml:id | @key)">
                                    <a href="{i18n:href(concat((@xml:id | @key), '.html'))}">
                                        <xsl:value-of select="."/>
                                    </a>
                                </xsl:when>
                                <xsl:otherwise>
                                    <xsl:value-of select="."/>
                                </xsl:otherwise>
                            </xsl:choose>
                            <xsl:if test="@ref">
                                <a href="{@ref}" target="_blank">
                                    <img src="images/wiki.png" alt="Wikidata"
                                        title="{i18n:t('Wikidata-Eintrag öffnen')}" class="icon"/>
                                </a>
                            </xsl:if>
                            <xsl:if test="position() != last()">, </xsl:if>
                        </xsl:for-each>
                    </dd>
                </div>
            </xsl:if>

            <xsl:if test="tei:bibl/tei:title">
                <div class="meta-row">
                    <dt><xsl:value-of select="i18n:t('Enthalten in')"/></dt>
                    <dd>
                        <xsl:for-each select="tei:bibl">
                            <xsl:choose>
                                <xsl:when test="(@xml:id | @key)">
                                    <a href="{i18n:href(concat((@xml:id | @key), '.html'))}">
                                        <xsl:value-of select="tei:title"/>
                                    </a>
                                </xsl:when>
                                <xsl:otherwise>
                                    <xsl:value-of select="tei:title"/>
                                </xsl:otherwise>
                            </xsl:choose>
                            <xsl:if test="@ref">
                                <a href="{@ref}" target="_blank">
                                    <img src="images/wiki.png" alt="Wikidata"
                                        title="{i18n:t('Wikidata-Eintrag öffnen')}" class="icon"/>
                                </a>
                            </xsl:if>
                            <xsl:if test="position() != last()">, </xsl:if>
                        </xsl:for-each>
                    </dd>
                </div>
            </xsl:if>

            <xsl:if test="tei:ref">
                <div class="meta-row">
                    <dt><xsl:value-of select="i18n:t('Digitalisat')"/></dt>
                    <dd>
                        <xsl:for-each select="tei:ref">
                            <a href="{@target}" target="_blank">
                                <xsl:value-of select="text()"/>
                            </a>
                            <xsl:if test="position() != last()">, </xsl:if>
                        </xsl:for-each>
                    </dd>
                </div>
            </xsl:if>
        </dl>
    </xsl:template>

    <!-- publisher -->
    <xsl:template match="self::tei:publisher">
        <xsl:variable name="id" select="(@xml:id | @key)"/>
        <dl class="meta-dl">
            <div class="meta-row">
                <dt><xsl:value-of select="i18n:t('Typ')"/></dt>
                <dd><xsl:value-of select="i18n:t('Verlag/Druckerei')"/></dd>
            </div>
        </dl>
        <xsl:variable name="matches" select="//tei:bibl[tei:publisher/@key = $id]"/>
        <xsl:variable name="count" select="count($matches)"/>
        <xsl:if test="$count &gt; 0">
            <p class="align-left meta-works-heading">
                <xsl:choose>
                    <xsl:when test="$count = 1"><xsl:value-of select="i18n:t('Ein Werk in der Datenbank:')"/></xsl:when>
                    <xsl:otherwise><xsl:value-of select="$count"/><xsl:value-of select="i18n:t(' Werke in der Datenbank:')"/></xsl:otherwise>
                </xsl:choose>
            </p>
            <ul>
                <xsl:for-each select="$matches">
                    <xsl:sort select="
                            if (normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1]) != '') then
                                0
                            else
                                1" data-type="number"/>
                    <xsl:sort
                        select="lower-case(normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1]))"/>
                    <xsl:variable name="t"
                        select="normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1])"/>
                    <li>
                        <a href="{i18n:href(concat((@xml:id | @key), '.html'))}">
                            <xsl:choose>
                                <xsl:when test="$t != ''">
                                    <xsl:value-of select="$t"/>
                                </xsl:when>
                                <xsl:otherwise>[??]</xsl:otherwise>
                            </xsl:choose>
                        </a>
                    </li>
                </xsl:for-each>
            </ul>
        </xsl:if>
    </xsl:template>

    <!-- author -->
    <xsl:template match="self::tei:author">
        <div>
            <dl class="meta-dl">
                <div class="meta-row">
                    <dt><xsl:value-of select="i18n:t('Typ')"/></dt>
                    <dd><xsl:value-of select="i18n:t('Autor_in')"/></dd>
                </div>
                <xsl:variable name="id" select="(@xml:id | @key)"/>
                <xsl:variable name="matches" select="//tei:bibl[tei:author/@key = $id]"/>
                <xsl:variable name="count" select="count($matches)"/>
                <xsl:if test="$count &gt; 0">

                    <xsl:variable name="rdf" select="doc('../data/rdf/authors.rdf')"/>
                    <xsl:variable name="person-iri"
                        select="concat('https://sappho-digital.com/person/', $id)"/>
                    <xsl:variable name="person"
                        select="$rdf//ecrm:E21_Person[@rdf:about = $person-iri]"/>

                    <xsl:variable name="birth-iri" select="$person/ecrm:P98i_was_born/@rdf:resource"/>
                    <xsl:variable name="death-iri" select="$person/ecrm:P100i_died_in/@rdf:resource"/>

                    <xsl:variable name="birth"
                        select="$rdf//ecrm:E67_Birth[@rdf:about = $birth-iri]"/>
                    <xsl:variable name="death"
                        select="$rdf//ecrm:E69_Death[@rdf:about = $death-iri]"/>

                    <xsl:variable name="bdate"
                        select="$rdf//ecrm:E52_Time-Span[@rdf:about = $birth/ecrm:P4_has_time-span/@rdf:resource]/rdfs:label"/>
                    <xsl:variable name="ddate"
                        select="$rdf//ecrm:E52_Time-Span[@rdf:about = $death/ecrm:P4_has_time-span/@rdf:resource]/rdfs:label"/>

                    <xsl:variable name="bplace"
                        select="$rdf//ecrm:E53_Place[ecrm:P7i_witnessed/ecrm:E67_Birth[@rdf:about = $birth-iri]]"/>
                    <xsl:variable name="dplace"
                        select="$rdf//ecrm:E53_Place[ecrm:P7i_witnessed/ecrm:E69_Death[@rdf:about = $death-iri]]"/>

                    <xsl:if test="$bdate or $bplace">
                        <div class="meta-row">
                            <dt><xsl:value-of select="i18n:t('Geboren')"/></dt>
                            <dd>
                                <xsl:value-of
                                    select="local:format-partial-date(string(($bdate)[1]))"/>
                                <xsl:if test="$bplace">
                                    <xsl:text>, </xsl:text>
                                    <xsl:variable name="label"
                                        select="string(($bplace/rdfs:label[@xml:lang = $lang], $bplace/rdfs:label)[1])"/>
                                    <xsl:variable name="id"
                                        select="tokenize(string(($bplace/@rdf:about)[1]), '/')[last()]"/>
                                    <xsl:variable name="iri"
                                        select="concat('https://sappho-digital.com/place/', $id)"/>
                                    <xsl:variable name="hasPlace"
                                        select="exists($works//ecrm:E53_Place[@rdf:about = $iri])"/>
                                    <xsl:variable name="wd" select="
                                            string((
                                            ($bplace/owl:sameAs[@rdf:resource[contains(., 'wikidata.org')]]/@rdf:resource)[1]
                                            ))"/>
                                    <xsl:choose>
                                        <xsl:when test="$hasPlace">
                                            <a href="{i18n:href(concat($id, '.html'))}">
                                                <xsl:value-of select="$label"/>
                                            </a>
                                        </xsl:when>
                                        <xsl:otherwise>
                                            <xsl:value-of select="$label"/>
                                        </xsl:otherwise>
                                    </xsl:choose>
                                    <xsl:if test="$wd">
                                        <a href="{$wd}" target="_blank" rel="noopener">
                                            <img src="images/wiki.png" alt="Wikidata"
                                                title="{i18n:t('Wikidata-Eintrag öffnen')}" class="icon"/>
                                        </a>
                                    </xsl:if>
                                </xsl:if>
                            </dd>
                        </div>
                    </xsl:if>

                    <xsl:if test="$ddate or $dplace">
                        <div class="meta-row">
                            <dt><xsl:value-of select="i18n:t('Gestorben')"/></dt>
                            <dd>
                                <xsl:value-of
                                    select="local:format-partial-date(string(($ddate)[1]))"/>
                                <xsl:if test="$dplace">
                                    <xsl:text>, </xsl:text>
                                    <xsl:variable name="label"
                                        select="string(($dplace/rdfs:label[@xml:lang = $lang], $dplace/rdfs:label)[1])"/>
                                    <xsl:variable name="id"
                                        select="tokenize(string(($dplace/@rdf:about)[1]), '/')[last()]"/>
                                    <xsl:variable name="iri"
                                        select="concat('https://sappho-digital.com/place/', $id)"/>
                                    <xsl:variable name="hasPlace"
                                        select="exists($works//ecrm:E53_Place[@rdf:about = $iri])"/>
                                    <xsl:variable name="wd" select="
                                            string((
                                            ($dplace/owl:sameAs[@rdf:resource[contains(., 'wikidata.org')]]/@rdf:resource)[1]
                                            ))"/>
                                    <xsl:choose>
                                        <xsl:when test="$hasPlace">
                                            <a href="{i18n:href(concat($id, '.html'))}">
                                                <xsl:value-of select="$label"/>
                                            </a>
                                        </xsl:when>
                                        <xsl:otherwise>
                                            <xsl:value-of select="$label"/>
                                        </xsl:otherwise>
                                    </xsl:choose>
                                    <xsl:if test="$wd">
                                        <a href="{$wd}" target="_blank" rel="noopener">
                                            <img src="images/wiki.png" alt="Wikidata"
                                                title="{i18n:t('Wikidata-Eintrag öffnen')}" class="icon"/>
                                        </a>
                                    </xsl:if>
                                </xsl:if>
                            </dd>
                        </div>
                    </xsl:if>
                </xsl:if>
            </dl>

            <xsl:variable name="id" select="(@xml:id | @key)"/>
            <xsl:variable name="matches" select="//tei:bibl[tei:author/@key = $id]"/>
            <xsl:variable name="count" select="count($matches)"/>
            <xsl:if test="$count &gt; 0">
                <p class="align-left meta-works-heading">
                    <xsl:choose>
                        <xsl:when test="$count = 1"><xsl:value-of select="i18n:t('Ein Werk in der Datenbank:')"/></xsl:when>
                        <xsl:otherwise><xsl:value-of select="$count"/><xsl:value-of select="i18n:t(' Werke in der Datenbank:')"/></xsl:otherwise>
                    </xsl:choose>
                </p>
                <ul>
                    <xsl:for-each select="$matches">
                        <xsl:sort select="
                                if (normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1]) != '') then
                                    0
                                else
                                    1" data-type="number"/>
                        <xsl:sort
                            select="lower-case(normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1]))"/>
                        <xsl:variable name="t"
                            select="normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1])"/>
                        <li>
                            <a href="{i18n:href(concat((@xml:id | @key), '.html'))}">
                                <xsl:choose>
                                    <xsl:when test="$t != ''">
                                        <xsl:value-of select="$t"/>
                                    </xsl:when>
                                    <xsl:otherwise>[??]</xsl:otherwise>
                                </xsl:choose>
                            </a>
                        </li>
                    </xsl:for-each>
                </ul>
            </xsl:if>
        </div>
    </xsl:template>

    <!-- place -->
    <xsl:template match="self::tei:pubPlace">
        <div>
            <dl class="meta-dl">
                <div class="meta-row">
                    <dt><xsl:value-of select="i18n:t('Typ')"/></dt>
                    <dd><xsl:value-of select="i18n:t('Publikations-/Aufführungsort')"/></dd>
                </div>
            </dl>
            <xsl:variable name="id" select="(@xml:id | @key)"/>
            <xsl:variable name="matches" select="//tei:bibl[tei:pubPlace/@key = $id]"/>
            <xsl:variable name="count" select="count($matches)"/>
            <xsl:if test="$count &gt; 0">
                <p class="align-left meta-works-heading">
                    <xsl:choose>
                        <xsl:when test="$count = 1"><xsl:value-of select="i18n:t('Ein Werk in der Datenbank:')"/></xsl:when>
                        <xsl:otherwise><xsl:value-of select="$count"/><xsl:value-of select="i18n:t(' Werke in der Datenbank:')"/></xsl:otherwise>
                    </xsl:choose>
                </p>
                <ul>
                    <xsl:for-each select="$matches">
                        <xsl:sort select="
                                if (normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1]) != '') then
                                    0
                                else
                                    1" data-type="number"/>
                        <xsl:sort
                            select="lower-case(normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1]))"/>
                        <xsl:variable name="t"
                            select="normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1])"/>

                        <li>
                            <a href="{i18n:href(concat((@xml:id | @key), '.html'))}">
                                <xsl:choose>
                                    <xsl:when test="$t != ''">
                                        <xsl:value-of select="$t"/>
                                    </xsl:when>
                                    <xsl:otherwise>[??]</xsl:otherwise>
                                </xsl:choose>
                            </a>
                        </li>
                    </xsl:for-each>
                </ul>
            </xsl:if>
        </div>
    </xsl:template>

    <!-- superwork -->
    <xsl:template match="tei:bibl[tei:title[@type = 'work']]" priority="2">
        <xsl:variable name="currentId" select="(@xml:id | @key)"/>

        <xsl:variable name="containedWorks" select="//tei:bibl[tei:bibl/@key = $currentId]"/>

        <xsl:next-match/>

        <xsl:if test="count($containedWorks) &gt; 0">
            <dl class="meta-dl">
                <div class="meta-row">
                    <dt><xsl:value-of select="i18n:t('Enthält')"/></dt>
                    <dd>
                        <xsl:for-each select="$containedWorks">
                            <xsl:sort select="
                                    if (normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1]) != '') then
                                        0
                                    else
                                        1" data-type="number"/>
                            <xsl:sort
                                select="lower-case(normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1]))"/>
                            <xsl:variable name="t"
                                select="normalize-space((tei:title[@type = 'text'][1], tei:title[1])[1])"/>
                            <a href="{i18n:href(concat((@xml:id | @key), '.html'))}">
                                <xsl:choose>
                                    <xsl:when test="$t != ''">
                                        <xsl:value-of select="$t"/>
                                    </xsl:when>
                                    <xsl:otherwise>[??]</xsl:otherwise>
                                </xsl:choose>
                            </a>
                            <xsl:if test="tei:author">
                                <xsl:text> (</xsl:text>
                                <xsl:choose>
                                    <xsl:when test="tei:author[1]/@key">
                                        <a href="{i18n:href(concat(tei:author[1]/@key, '.html'))}">
                                            <xsl:value-of select="tei:author[1]"/>
                                        </a>
                                    </xsl:when>
                                    <xsl:otherwise>
                                        <xsl:value-of select="tei:author[1]"/>
                                    </xsl:otherwise>
                                </xsl:choose>
                                <xsl:text>)</xsl:text>
                            </xsl:if>
                            <xsl:if test="@ref">
                                <a href="{@ref}" target="_blank">
                                    <img src="images/wiki.png" alt="Wikidata"
                                        title="{i18n:t('Wikidata-Eintrag öffnen')}" class="icon"/>
                                </a>
                            </xsl:if>
                            <xsl:if test="position() != last()">, </xsl:if>
                        </xsl:for-each>
                    </dd>
                </div>

                <xsl:if test="$containedWorks/tei:date[@type = 'published']">
                    <div class="meta-row">
                        <dt><xsl:value-of select="i18n:t('Publ.-/Aufführungsjahr')"/></dt>
                        <dd>
                            <xsl:for-each-group
                                select="$containedWorks/tei:date[@type = 'published']"
                                group-by="string()">
                                <xsl:value-of select="current-grouping-key()"/>
                                <xsl:if test="position() != last()">, </xsl:if>
                            </xsl:for-each-group>
                        </dd>
                    </div>
                </xsl:if>

                <xsl:if test="$containedWorks/tei:pubPlace">
                    <div class="meta-row">
                        <dt><xsl:value-of select="i18n:t('Publ.-/Aufführungsort')"/></dt>
                        <dd>
                            <xsl:for-each-group select="$containedWorks/tei:pubPlace" group-by="
                                    if (@xml:id | @key) then
                                        (@xml:id | @key)
                                    else
                                        lower-case(normalize-space(string(.)))">
                                <xsl:sort select="
                                        if (normalize-space(string(current-group()[1])) != '') then
                                            0
                                        else
                                            1" data-type="number"/>
                                <xsl:sort
                                    select="lower-case(normalize-space(string(current-group()[1])))"/>
                                <xsl:variable name="id"
                                    select="string((current-group()/(@xml:id | @key))[1])"/>
                                <xsl:variable name="ref" select="string((current-group()/@ref)[1])"/>
                                <xsl:variable name="t"
                                    select="normalize-space(string(current-group()[1]))"/>
                                <xsl:choose>
                                    <xsl:when test="$id">
                                        <a href="{i18n:href(concat($id, '.html'))}">
                                            <xsl:choose>
                                                <xsl:when test="$t != ''">
                                                  <xsl:value-of select="current-group()[1]"/>
                                                </xsl:when>
                                                <xsl:otherwise>[??]</xsl:otherwise>
                                            </xsl:choose>
                                        </a>
                                    </xsl:when>
                                    <xsl:otherwise>
                                        <xsl:choose>
                                            <xsl:when test="$t != ''">
                                                <xsl:value-of select="current-group()[1]"/>
                                            </xsl:when>
                                            <xsl:otherwise>[??]</xsl:otherwise>
                                        </xsl:choose>
                                    </xsl:otherwise>
                                </xsl:choose>
                                <xsl:if test="$ref">
                                    <a href="{$ref}" target="_blank">
                                        <img src="images/wiki.png" alt="Wikidata"
                                            title="{i18n:t('Wikidata-Eintrag öffnen')}" class="icon"/>
                                    </a>
                                </xsl:if>
                                <xsl:if test="position() != last()">, </xsl:if>
                            </xsl:for-each-group>
                        </dd>
                    </div>
                </xsl:if>

                <xsl:if test="$containedWorks/tei:publisher">
                    <div class="meta-row">
                        <dt>Verlag/Druckerei</dt>
                        <dd>
                            <xsl:for-each-group select="$containedWorks/tei:publisher" group-by="
                                    if (@xml:id | @key) then
                                        (@xml:id | @key)
                                    else
                                        lower-case(normalize-space(string(.)))">
                                <xsl:sort select="
                                        if (normalize-space(string(current-group()[1])) != '') then
                                            0
                                        else
                                            1" data-type="number"/>
                                <xsl:sort
                                    select="lower-case(normalize-space(string(current-group()[1])))"/>
                                <xsl:variable name="id"
                                    select="string((current-group()/(@xml:id | @key))[1])"/>
                                <xsl:variable name="ref" select="string((current-group()/@ref)[1])"/>
                                <xsl:variable name="t"
                                    select="normalize-space(string(current-group()[1]))"/>
                                <xsl:choose>
                                    <xsl:when test="$id">
                                        <a href="{i18n:href(concat($id, '.html'))}">
                                            <xsl:choose>
                                                <xsl:when test="$t != ''">
                                                  <xsl:value-of select="current-group()[1]"/>
                                                </xsl:when>
                                                <xsl:otherwise>[??]</xsl:otherwise>
                                            </xsl:choose>
                                        </a>
                                    </xsl:when>
                                    <xsl:otherwise>
                                        <xsl:choose>
                                            <xsl:when test="$t != ''">
                                                <xsl:value-of select="current-group()[1]"/>
                                            </xsl:when>
                                            <xsl:otherwise>[??]</xsl:otherwise>
                                        </xsl:choose>
                                    </xsl:otherwise>
                                </xsl:choose>
                                <xsl:if test="$ref">
                                    <a href="{$ref}" target="_blank">
                                        <img src="images/wiki.png" alt="Wikidata"
                                            title="{i18n:t('Wikidata-Eintrag öffnen')}" class="icon"/>
                                    </a>
                                </xsl:if>
                                <xsl:if test="position() != last()">, </xsl:if>
                            </xsl:for-each-group>
                        </dd>
                    </div>
                </xsl:if>
            </dl>
        </xsl:if>
    </xsl:template>

    <!-- functions for dates -->

    <xsl:function name="local:month-name-de" as="xs:string">
        <xsl:param name="m" as="xs:integer"/>
        <xsl:sequence select="
                if ($lang = 'en') then
                    ('January', 'February', 'March', 'April', 'May', 'June',
                    'July', 'August', 'September', 'October', 'November', 'December')[$m]
                else
                    ('Januar', 'Februar', 'März', 'April', 'Mai', 'Juni',
                    'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember')[$m]"/>
    </xsl:function>

    <xsl:function name="local:format-partial-date" as="xs:string?">
        <xsl:param name="lex" as="xs:string?"/>
        <xsl:variable name="s" select="normalize-space($lex)"/>

        <xsl:choose>
            <!-- YYYY-MM-DD -->
            <xsl:when test="$s castable as xs:date">
                <xsl:variable name="d" select="xs:date($s)"/>
                <xsl:sequence
                    select="
                        if ($lang = 'en') then
                            concat(day-from-date($d), ' ', local:month-name-de(month-from-date($d)), ' ', year-from-date($d))
                        else
                            concat(day-from-date($d), '. ', local:month-name-de(month-from-date($d)), ' ', year-from-date($d))"
                />
            </xsl:when>

            <!-- YYYY-MM -->
            <xsl:when test="$s castable as xs:gYearMonth">
                <xsl:variable name="d" select="xs:date(concat($s, '-01'))"/>
                <xsl:sequence
                    select="concat(local:month-name-de(month-from-date($d)), ' ', year-from-date($d))"
                />
            </xsl:when>

            <!-- YYYY -->
            <xsl:when test="$s castable as xs:gYear">
                <xsl:sequence select="string($s)"/>
            </xsl:when>

            <!-- YYYY-MM-00 or YYYY-00-.. -->
            <xsl:when test="matches($s, '^\d{4}-\d{2}-\d{2}$')">
                <xsl:variable name="y" select="substring($s, 1, 4)"/>
                <xsl:variable name="m" select="substring($s, 6, 2)"/>
                <xsl:variable name="d" select="substring($s, 9, 2)"/>
                <xsl:choose>
                    <xsl:when test="$m = '00'">
                        <xsl:sequence select="$y"/>
                    </xsl:when>
                    <xsl:when
                        test="$d = '00' and $m castable as xs:integer and xs:integer($m) ge 1 and xs:integer($m) le 12">
                        <xsl:sequence select="concat(local:month-name-de(xs:integer($m)), ' ', $y)"
                        />
                    </xsl:when>
                    <xsl:otherwise>
                        <xsl:sequence select="$s"/>
                    </xsl:otherwise>
                </xsl:choose>
            </xsl:when>

            <!-- YYYY-00 -->
            <xsl:when test="matches($s, '^\d{4}-00$')">
                <xsl:sequence select="substring($s, 1, 4)"/>
            </xsl:when>

            <!-- Fallback -->
            <xsl:otherwise>
                <xsl:sequence select="$s"/>
            </xsl:otherwise>
        </xsl:choose>

    </xsl:function>

    <xsl:function name="local:norm-label" as="xs:string">
        <xsl:param name="s" as="xs:string?"/>
        <xsl:variable name="t0" select="normalize-space(string($s))"/>
        <xsl:variable name="t1" select="lower-case(normalize-unicode($t0, 'NFKC'))"/>
        <xsl:sequence select="replace($t1, '\s+', ' ')"/>
    </xsl:function>

</xsl:stylesheet>
