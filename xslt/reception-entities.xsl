<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
    xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema#"
    xmlns:skos="http://www.w3.org/2004/02/skos/core#"
    xmlns:intro="https://w3id.org/lso/intro/"
    xmlns:ecrm="http://erlangen-crm.org/current/" xmlns:u="urn:util"
    xmlns:i18n="urn:sappho-digital:i18n" exclude-result-prefixes="xs u i18n"
    version="3.0">

    <xsl:import href="./partials/html_navbar.xsl"/>
    <xsl:import href="./partials/html_head.xsl"/>
    <xsl:import href="./partials/html_footer.xsl"/>

    <xsl:variable name="receptionEntities" select="doc('../data/rdf/sappho-reception.rdf')"/>
    <xsl:variable name="vocab" select="doc('../documentation/vocab/vocab.rdf')"/>

    <xsl:strip-space elements="*"/>
    <xsl:key name="by-about" match="*[@rdf:about]" use="@rdf:about"/>
    <xsl:key name="by-resource-ref" match="*[*[@rdf:resource]]" use="*/@rdf:resource"/>

    <xsl:key name="rels-by-sim" match="intro:INT31_IntertextualRelation"
        use="intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)"/>
    <xsl:key name="rels-by-phr" match="intro:INT31_IntertextualRelation"
        use="intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)"/>

    <xsl:key name="acts-by-feature" match="*[@rdf:about][intro:R17_actualizesFeature]"
        use="intro:R17_actualizesFeature/@rdf:resource"/>
    <xsl:key name="acts-by-feature2" match="intro:INT2_ActualizationOfFeature" use="
            (intro:R17_actualizesFeature/@rdf:resource
            | intro:R17_actualizesFeature/*/@rdf:about)"/>
    <xsl:key name="texts-by-act" match="*[@rdf:about][intro:R18i_actualizationFoundOn]"
        use="intro:R18i_actualizationFoundOn/(@rdf:resource | *[1]/@rdf:about)"/>

    <!-- vocab -->

    <xsl:template match="/">
        <xsl:variable name="cs"
            select="$vocab/rdf:RDF/*[rdf:type/@rdf:resource = 'http://www.w3.org/2004/02/skos/core#ConceptScheme']"/>
        <xsl:variable name="tops"
            select="$vocab/rdf:RDF/*[@rdf:about = $cs/skos:hasTopConcept/@rdf:resource]"/>

        <xsl:result-document href="../html/{i18n:href('vokabular.html')}">
            <html lang="{$lang}">
                <head>
                    <xsl:call-template name="html_head">
                        <xsl:with-param name="html_title"
                            select="i18n:t('Vokabular zur literarischen Sappho-Rezeption')"/>
                        <xsl:with-param name="html_description"
                            select="i18n:t('SKOS-Vokabular mit über 400 Konzepten zu Motiven, Themen, Stoffen und weiteren Phänomenen der literarischen Sappho-Rezeption.')"/>
                        <xsl:with-param name="current_page" select="i18n:href('vokabular.html')"/>
                    </xsl:call-template>
                    <script src="./js/details-lazy.js" defer="defer"/>
                </head>
                <body class="page">
                    <div class="hfeed site" id="page">
                        <xsl:call-template name="nav_bar">
                            <xsl:with-param name="current_page" select="i18n:href('vokabular.html')"/>
                        </xsl:call-template>
                        <div class="container-fluid">
                            <div class="card">
                                <div class="card-header">
                                    <h1>
                                        <xsl:value-of
                                            select="($cs/skos:prefLabel[@xml:lang = $lang], $cs/skos:prefLabel[@xml:lang = (if ($lang = 'en') then 'de' else 'en')], $cs/skos:prefLabel, 'Vokabular')[1]"
                                        />
                                    </h1>
                                    <p class="align-left">
                                        <xsl:value-of
                                            select="normalize-space(($cs/skos:scopeNote[@xml:lang = $lang], $cs/skos:scopeNote)[1])"
                                        />
                                    </p>
                                    <xsl:if test="$lang = 'en'">
                                        <p class="align-left smaller-text"><em><xsl:value-of
                                                    select="i18n:t('Die Definitionen und Anmerkungen zu den einzelnen Konzepten sind maschinell aus dem Deutschen übersetzt.')"
                                                /></em></p>
                                    </xsl:if>
                                </div>

                                <div class="card-body skos-wrap">
                                    <ul class="skos-tree">
                                        <xsl:for-each select="distinct-values($tops/@rdf:about)">
                                            <xsl:variable name="top"
                                                select="$vocab/rdf:RDF/*[@rdf:about = current()]"/>
                                            <xsl:call-template name="render-concept">
                                                <xsl:with-param name="node" select="$top"/>
                                                <xsl:with-param name="open" select="false()"/>
                                                <xsl:with-param name="toplevel" select="true()"/>
                                            </xsl:call-template>
                                        </xsl:for-each>
                                    </ul>
                                </div>
                            </div>
                        </div>
                        <xsl:call-template name="html_footer"/>
                    </div>
                </body>
            </html>
        </xsl:result-document>

        <xsl:apply-templates select="/" mode="intertexts"/>
        <xsl:apply-templates select="/" mode="features"/>
    </xsl:template>

    <xsl:template name="label">
        <xsl:param name="n"/>
        <xsl:variable name="rawLabel"
            select="($n/skos:prefLabel[@xml:lang = $lang], $n/skos:prefLabel[@xml:lang = (if ($lang = 'en') then 'de' else 'en')], $n/skos:prefLabel, $n/rdfs:label, $n/@rdf:about)[1]"/>
        <!-- Liebe (Motiv) -> Liebe; andere Zusätze wie (Ablehnung) bleiben stehen -->
        <xsl:value-of
            select="normalize-space(replace($rawLabel, '\s*\((Motive?|motifs?|Thema|Themen|topics?)\)', ''))"/>
    </xsl:template>

    <xsl:template name="render-concept">
        <xsl:param name="node" as="element()"/>
        <xsl:param name="open" as="xs:boolean" select="false()"/>
        <xsl:param name="toplevel" as="xs:boolean" select="false()"/>

        <xsl:variable name="narrowerUris" select="$node/skos:narrower/@rdf:resource"/>
        <xsl:variable name="children" select="$node/ancestor::rdf:RDF/*[@rdf:about = $narrowerUris]"/>

        <xsl:variable name="thisAbout" select="string($node/@rdf:about)"/>

        <xsl:variable name="directUris" select="
                distinct-values((
                $thisAbout,
                $receptionEntities//*[@rdf:about][skos:exactMatch/@rdf:resource = $thisAbout]/@rdf:about,
                $receptionEntities//*[@rdf:about = $thisAbout]/skos:exactMatch/@rdf:resource
                ))
                "/>

        <xsl:variable name="featActUris" as="xs:string*" select="
                distinct-values((
                key('acts-by-feature', $directUris, $receptionEntities)/@rdf:about,
                key('acts-by-feature2', $directUris, $receptionEntities)/@rdf:about,
                key('by-about', $directUris, $receptionEntities)/intro:R17i_featureActualizedIn/(@rdf:resource | *[1]/@rdf:about)
                ))"/>

        <xsl:variable name="textsViaActs" as="xs:string*" select="
                distinct-values(
                key('by-about', $featActUris, $receptionEntities)
                /intro:R18i_actualizationFoundOn/(@rdf:resource | *[1]/@rdf:about)[matches(., '/bibl_')]
                )"/>

        <xsl:variable name="occRels" select="
                $receptionEntities//intro:INT31_IntertextualRelation[
                intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about) = $directUris
                or intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about) = $directUris
                ]"/>
        <xsl:variable name="textsViaRels" as="xs:string*" select="
                distinct-values(data(
                $occRels/(intro:R13_hasReferringEntity | intro:R12_hasReferredToEntity)/(@rdf:resource | *[1]/@rdf:about)
                ))[matches(., '/bibl_')]"/>

        <xsl:variable name="occTexts" as="xs:string*"
            select="distinct-values(($textsViaActs, $textsViaRels))"/>

        <li>
            <xsl:choose>
                <xsl:when test="exists($children)">
                    <details>
                        <xsl:if test="$open">
                            <xsl:attribute name="open">open</xsl:attribute>
                        </xsl:if>
                        <summary class="has-children">
                            <xsl:call-template name="label">
                                <xsl:with-param name="n" select="$node"/>
                            </xsl:call-template>
                        </summary>
                        <xsl:if test="not($toplevel)">
                            <xsl:variable name="vocabId" select="replace($thisAbout, '^.*/', '')"/>
                            <xsl:if test="$vocabId != ''">
                                <div class="vocab-id smaller-text indent">
                                    <strong>ID:</strong>
                                    <xsl:text> </xsl:text>
                                    <xsl:value-of select="$vocabId"/>
                                </div>
                            </xsl:if>
                        </xsl:if>

                        <template data-lazy="">
                            <div class="skos-children">
                                <xsl:if test="$node/skos:definition or $node/skos:scopeNote">
                                    <div class="skos-note">
                                        <xsl:if test="$node/skos:definition">
                                            <p class="align-left smaller-text breakable"
                                                  ><strong>Definition:</strong>
                                                <xsl:text> </xsl:text>
                                                <xsl:value-of
                                                  select="normalize-space(($node/skos:definition[@xml:lang = $lang], $node/skos:definition)[1])"
                                                />
                                            </p>
                                        </xsl:if>
                                        <xsl:if test="$node/skos:scopeNote">
                                            <p class="align-left smaller-text breakable">
                                                <xsl:value-of
                                                  select="normalize-space(($node/skos:scopeNote[@xml:lang = $lang], $node/skos:scopeNote)[1])"
                                                />
                                            </p>
                                        </xsl:if>
                                    </div>
                                </xsl:if>

                                <!-- externe SKOS-Matches -->
                                <xsl:variable name="matchProps"
                                    select="$node/*[contains(local-name(), 'Match') and namespace-uri() = 'http://www.w3.org/2004/02/skos/core#']"/>
                                <xsl:if test="exists($matchProps)">
                                    <div class="skos-note">
                                        <xsl:for-each-group select="$matchProps"
                                            group-by="local-name()">
                                            <xsl:sort select="local-name()"/>
                                            <div class="smaller-text indent">
                                                <strong>
                                                  <xsl:text>skos:</xsl:text>
                                                  <xsl:value-of select="local-name()"/>
                                                  <xsl:text>:</xsl:text>
                                                </strong>
                                                <xsl:text> </xsl:text>
                                                <xsl:for-each select="current-group()">
                                                  <a href="{@rdf:resource}" target="_blank"
                                                  rel="noopener">
                                                  <xsl:value-of select="@rdf:resource"/>
                                                  </a>
                                                  <xsl:if test="position() != last()">, </xsl:if>
                                                </xsl:for-each>
                                            </div>
                                        </xsl:for-each-group>
                                    </div>
                                </xsl:if>

                                <!-- interne skos:related -->
                                <xsl:variable name="relatedUris"
                                    select="$node/skos:related/@rdf:resource"/>
                                <xsl:if test="exists($relatedUris)">
                                    <div class="skos-note">
                                        <div class="smaller-text indent">
                                            <strong>skos:related:</strong>
                                            <xsl:text> </xsl:text>
                                            <xsl:variable name="relatedItems">
                                                <xsl:for-each select="$relatedUris">
                                                  <xsl:variable name="relUri" select="string(.)"/>
                                                  <xsl:variable name="relNode"
                                                  select="$vocab/rdf:RDF/*[@rdf:about = $relUri]"/>
                                                  <xsl:variable name="relRawLabel"
                                                  select="string(($relNode/skos:prefLabel[@xml:lang = $lang], $relNode/skos:prefLabel[@xml:lang = (if ($lang = 'en') then 'de' else 'en')], $relNode/skos:prefLabel, $relNode/rdfs:label, $relUri)[1])"/>
                                                  <xsl:variable name="relTypeMatch"
                                                  select="replace($relRawLabel, '^.*\(([^)]*)\)\s*$', '$1')"/>
                                                  <xsl:variable name="relType" select="
                                                            if ($relTypeMatch != $relRawLabel) then
                                                                $relTypeMatch
                                                            else
                                                                ''"/>
                                                  <xsl:variable name="relLabel"
                                                  select="normalize-space(replace($relRawLabel, '\s*\([^)]*\)\s*$', ''))"/>
                                                  <item label="{$relLabel}" type="{$relType}"
                                                  uri="{$relUri}"/>
                                                </xsl:for-each>
                                            </xsl:variable>
                                            <xsl:for-each select="$relatedItems/item">
                                                <xsl:sort select="@type"/>
                                                <xsl:sort select="lower-case(@label)"/>
                                                <xsl:value-of select="@label"/>
                                                <xsl:if test="position() != last()">, </xsl:if>
                                            </xsl:for-each>
                                        </div>
                                    </div>
                                </xsl:if>

                                <xsl:if test="count($occTexts) &gt; 0">
                                    <div class="skos-note">
                                        <div class="smaller-text indent">
                                            <strong><xsl:value-of select="i18n:t('Vorkommnis in:')"/></strong>
                                            <xsl:text> </xsl:text>
                                            <xsl:for-each select="$occTexts">
                                                <xsl:sort select="lower-case(u:label(.))"/>
                                                <xsl:call-template name="render-label-or-link">
                                                  <xsl:with-param name="uri" select="."/>
                                                </xsl:call-template>
                                                <xsl:if test="position() != last()">, </xsl:if>
                                            </xsl:for-each>
                                        </div>
                                    </div>
                                </xsl:if>

                                <ul class="skos-tree">
                                    <xsl:for-each select="$children">
                                        <xsl:sort
                                            select="lower-case((skos:prefLabel[@xml:lang = $lang], skos:prefLabel[@xml:lang = (if ($lang = 'en') then 'de' else 'en')], skos:prefLabel, rdfs:label, @rdf:about)[1])"/>
                                        <xsl:call-template name="render-concept">
                                            <xsl:with-param name="node" select="."/>
                                        </xsl:call-template>
                                    </xsl:for-each>
                                </ul>
                            </div>
                        </template>
                    </details>
                </xsl:when>
                <xsl:otherwise>
                    <details open="open" onclick="return false" style="cursor:default">
                        <summary class="has-children leaf-summary">
                            <xsl:call-template name="label">
                                <xsl:with-param name="n" select="$node"/>
                            </xsl:call-template>
                        </summary>
                        <xsl:variable name="vocabId" select="replace($thisAbout, '^.*/', '')"/>
                        <xsl:if test="$vocabId != ''">
                            <div class="vocab-id smaller-text indent">
                                <strong>ID:</strong>
                                <xsl:text> </xsl:text>
                                <xsl:value-of select="$vocabId"/>
                            </div>
                        </xsl:if>

                        <xsl:if test="$node/skos:definition or $node/skos:scopeNote">
                            <div class="skos-note">
                                <xsl:value-of
                                    select="normalize-space(($node/skos:definition[@xml:lang = $lang], $node/skos:scopeNote[@xml:lang = $lang], $node/skos:definition, $node/skos:scopeNote)[1])"
                                />
                            </div>
                        </xsl:if>

                        <!-- externe SKOS-Matches -->
                        <xsl:variable name="matchPropsLeaf"
                            select="$node/*[contains(local-name(), 'Match') and namespace-uri() = 'http://www.w3.org/2004/02/skos/core#']"/>
                        <xsl:if test="exists($matchPropsLeaf)">
                            <div class="skos-note">
                                <xsl:for-each-group select="$matchPropsLeaf" group-by="local-name()">
                                    <xsl:sort select="local-name()"/>
                                    <div class="smaller-text indent">
                                        <strong>
                                            <xsl:text>skos:</xsl:text>
                                            <xsl:value-of select="local-name()"/>
                                            <xsl:text>:</xsl:text>
                                        </strong>
                                        <xsl:text> </xsl:text>
                                        <xsl:for-each select="current-group()">
                                            <a href="{@rdf:resource}" target="_blank" rel="noopener">
                                                <xsl:value-of select="@rdf:resource"/>
                                            </a>
                                            <xsl:if test="position() != last()">, </xsl:if>
                                        </xsl:for-each>
                                    </div>
                                </xsl:for-each-group>
                            </div>
                        </xsl:if>

                        <!-- interne skos:related -->
                        <xsl:variable name="relatedUrisLeaf"
                            select="$node/skos:related/@rdf:resource"/>
                        <xsl:if test="exists($relatedUrisLeaf)">
                            <div class="skos-note">
                                <div class="smaller-text indent">
                                    <strong>skos:related:</strong>
                                    <xsl:text> </xsl:text>
                                    <xsl:variable name="relatedItemsLeaf">
                                        <xsl:for-each select="$relatedUrisLeaf">
                                            <xsl:variable name="relUri" select="string(.)"/>
                                            <xsl:variable name="relNode"
                                                select="$vocab/rdf:RDF/*[@rdf:about = $relUri]"/>
                                            <xsl:variable name="relRawLabel"
                                                select="string(($relNode/skos:prefLabel[@xml:lang = $lang], $relNode/skos:prefLabel[@xml:lang = (if ($lang = 'en') then 'de' else 'en')], $relNode/skos:prefLabel, $relNode/rdfs:label, $relUri)[1])"/>
                                            <xsl:variable name="relTypeMatch"
                                                select="replace($relRawLabel, '^.*\(([^)]*)\)\s*$', '$1')"/>
                                            <xsl:variable name="relType" select="
                                                    if ($relTypeMatch != $relRawLabel) then
                                                        $relTypeMatch
                                                    else
                                                        ''"/>
                                            <xsl:variable name="relLabel"
                                                select="normalize-space(replace($relRawLabel, '\s*\([^)]*\)\s*$', ''))"/>
                                            <item label="{$relLabel}" type="{$relType}"
                                                uri="{$relUri}"/>
                                        </xsl:for-each>
                                    </xsl:variable>
                                    <xsl:for-each select="$relatedItemsLeaf/item">
                                        <xsl:sort select="@type"/>
                                        <xsl:sort select="lower-case(@label)"/>
                                        <xsl:value-of select="@label"/>
                                        <xsl:if test="position() != last()">, </xsl:if>
                                    </xsl:for-each>
                                </div>
                            </div>
                        </xsl:if>

                        <xsl:if test="count($occTexts) &gt; 0">
                            <div class="skos-note">
                                <div class="smaller-text indent">
                                    <strong><xsl:value-of select="i18n:t('Vorkommnis in:')"/></strong>
                                    <xsl:text> </xsl:text>
                                    <xsl:for-each select="$occTexts">
                                        <xsl:sort select="lower-case(u:label(.))"/>
                                        <xsl:call-template name="render-label-or-link">
                                            <xsl:with-param name="uri" select="."/>
                                        </xsl:call-template>
                                        <xsl:if test="position() != last()">, </xsl:if>
                                    </xsl:for-each>
                                </div>
                            </div>
                        </xsl:if>
                    </details>
                </xsl:otherwise>
            </xsl:choose>
        </li>
    </xsl:template>

    <!-- label helpers -->

    <xsl:template name="label-of-uri">
        <xsl:param name="uri" as="xs:string?"/>
        <xsl:choose>
            <xsl:when test="$uri and normalize-space($uri) != ''">
                <xsl:value-of select="u:label($uri)"/>
            </xsl:when>
            <xsl:otherwise>–</xsl:otherwise>
        </xsl:choose>
    </xsl:template>

    <xsl:function name="u:label" as="xs:string">
        <xsl:param name="uri" as="xs:string"/>

        <xsl:variable name="n1" select="key('by-about', $uri, $receptionEntities)"/>

        <xsl:variable name="n2" select="
                if (exists($n1)) then
                    $n1
                else
                    key('by-resource-ref', $uri, $receptionEntities)[1]
                "/>

        <xsl:variable name="featUri" select="
                if (exists($n2/intro:R17_actualizesFeature/(@rdf:resource | *[1]/@rdf:about)))
                then
                    string($n2/intro:R17_actualizesFeature/(@rdf:resource | *[1]/@rdf:about))
                else
                    ''
                "/>
        <xsl:variable name="featNode" select="
                if ($featUri != '') then
                    key('by-about', $featUri, $receptionEntities)
                else
                    ()
                "/>

        <xsl:variable name="rawLabel" select="
                normalize-space((
                $n2/rdfs:label[@xml:lang = $lang],
                $featNode/rdfs:label[@xml:lang = $lang],
                $n2/rdfs:label[@xml:lang = (if ($lang = 'en') then 'de' else 'en')],
                $featNode/rdfs:label[@xml:lang = (if ($lang = 'en') then 'de' else 'en')],
                $n2/rdfs:label,
                $featNode/rdfs:label,
                $n2/@rdf:about,
                $uri
                )[1])
                "/>

        <xsl:variable name="canon-phrase"
            select="if ($lang = 'en') then 'Intertextual relation between ' else 'Intertextuelle Beziehung zwischen '"/>
        <xsl:variable name="t1"
            select="replace($rawLabel, '^\s*intertextuelle\s+relation\s+zwischen\s+', $canon-phrase, 'i')"/>
        <xsl:variable name="t2"
            select="replace($t1, '^\s*intertextual\s+relation(ship)?\s+between\s+', $canon-phrase, 'i')"/>
        <xsl:variable name="t3"
            select="$t2"/>
        <xsl:variable name="t4"
            select="replace($t3, '^(Expression\s+creation\s+of|Expressionserstellung\s+von)\s+', '', 'i')"/>
        <xsl:variable name="t5"
            select="replace($t4, '^(Expression\s+of|Expression\s+von)\s+', '', 'i')"/>
        <xsl:variable name="t6" select="replace($t5, '(Fragment[^«»]*Voigt)', '$1', 'i')"/>
        <xsl:variable name="t7"
            select="if (contains($uri, '/expression/')) then $t6 else replace(replace($t6, '»', ''), '«', '')"/>
        <xsl:variable name="t8"
            select="replace($t7, '^\s*(Motif|Motiv|Topic|Thema|Plot|Stoff|Textpassage|Character|Figur)\s*:\s*', '', 'i')"/>
        <xsl:variable name="t9"
            select="replace($t8, '\s*\((place|Ort|person|Person|work|Werk|character|Figur|topos|Topos|motif|Motiv|topic|Thema|plot|Stoff)\)\s*', '', 'i')"/>
        <xsl:variable name="t10"
            select="replace($t9, '^(Reference\s+to|Referenz\s+auf)\s+', '', 'i')"/>
        <xsl:variable name="t11"
            select="replace($t10, '^(Passage\s+from|Passage\s+aus)\s+', '', 'i')"/>
        <xsl:variable name="t12"
            select="replace($t11, '^(Interpretation\s+von|Interpretation\s+of)\s+', '', 'i')"/>
        <xsl:sequence select="normalize-space($t12)"/>
    </xsl:function>

    <xsl:function name="u:sgpl" as="xs:string">
        <xsl:param name="n" as="xs:integer"/>
        <xsl:param name="sg" as="xs:string"/>
        <xsl:param name="pl" as="xs:string"/>
        <xsl:sequence select="
                if ($n = 1) then
                    $sg
                else
                    $pl"/>
    </xsl:function>

    <xsl:function name="u:work-id" as="xs:string?">
        <xsl:param name="uri" as="xs:string?"/>
        <xsl:sequence select="
                if (exists($uri) and matches($uri, 'bibl_[^/#?]+'))
                then
                    replace($uri, '.*?(bibl_[^/#?]+).*', '$1')
                else
                    ()"/>
    </xsl:function>

    <xsl:function name="u:work-href" as="xs:string?">
        <xsl:param name="uri" as="xs:string?"/>
        <xsl:variable name="tid" select="
                if ($uri and normalize-space($uri) != '') then
                    u:work-target-id($uri)
                else
                    ()"/>
        <xsl:variable name="id" select="($tid, u:work-id($uri))[1]"/>
        <xsl:sequence select="
                if ($id and normalize-space($id) != '') then
                    i18n:href(concat('https://sappho-digital.com/', $id, '.html'))
                else
                    ()"/>
    </xsl:function>

    <xsl:function name="u:work-id-any" as="xs:string?">
        <xsl:param name="uri" as="xs:string?"/>
        <xsl:sequence select="
                if ($uri and matches($uri, 'bibl_[^/#?]+'))
                then
                    replace($uri, '^.*(bibl_[^/#?]+).*$', '$1')
                else
                    ()
                "/>
    </xsl:function>

    <xsl:function name="u:workref-target-id" as="xs:string?">
        <xsl:param name="uri" as="xs:string"/>
        <xsl:sequence select="u:work-id-any($uri)"/>
    </xsl:function>

    <xsl:function name="u:work-label" as="xs:string">
        <xsl:param name="uri" as="xs:string"/>
        <!-- Aktualisierungen heißen »Werk (Werk) in Text«: Label des Features verwenden -->
        <xsl:variable name="feat" select="
                if (contains($uri, '/actualization/work_ref/')) then
                    u:workref-feature($uri)
                else
                    ()"/>
        <xsl:sequence select="u:label(($feat[. != ''], $uri)[1])"/>
    </xsl:function>

    <xsl:function name="u:work-target-key" as="xs:string">
        <xsl:param name="uri" as="xs:string"/>
        <xsl:variable name="tid" select="u:work-target-id($uri)"/>
        <xsl:sequence
            select="lower-case(normalize-space(($tid, u:norm-label(u:work-label($uri)))[1]))"/>
    </xsl:function>

    <xsl:function name="u:work-target-id" as="xs:string?">
        <xsl:param name="uri" as="xs:string"/>
        <xsl:variable name="n" select="key('by-about', $uri, $receptionEntities)"/>
        <xsl:choose>
            <xsl:when test="matches($uri, '/actualization/work_ref/')">
                <xsl:variable name="t" select="($n/ecrm:P67_refers_to/(@rdf:resource | *[1]/@rdf:about))[1]"/>
                <xsl:sequence select="
                        if ($t) then
                            u:work-id-any(string($t))
                        else
                            ()"/>
            </xsl:when>
            <xsl:when test="matches($uri, '/feature/work_ref/')">
                <xsl:variable name="actUris"
                    select="$n/intro:R17i_featureActualizedIn/(@rdf:resource | *[1]/@rdf:about)"/>
                <xsl:variable name="targetUris" select="
                        key('by-about', $actUris, $receptionEntities)
                        /ecrm:P67_refers_to/(@rdf:resource | *[1]/@rdf:about)[matches(., '/expression/')]"/>
                <xsl:sequence select="
                        if ($targetUris[1]) then
                            u:work-id-any(string($targetUris[1]))
                        else
                            ()"/>
            </xsl:when>
            <xsl:otherwise>
                <xsl:sequence select="u:work-id-any(string($uri))"/>
            </xsl:otherwise>
        </xsl:choose>
    </xsl:function>

    <xsl:function name="u:appellation-name" as="xs:string">
        <xsl:param name="label" as="xs:string"/>
        <xsl:sequence select="
                normalize-space(
                replace($label, '\s*\((person|character|Person|Figur)\)\s+in\s+.*$', '', 'i')
                )
                "/>
    </xsl:function>

    <xsl:function name="u:appellations-for" as="xs:string*">
        <xsl:param name="feature-uri" as="xs:string"/>
        <xsl:param name="text-uri" as="xs:string"/>

        <xsl:variable name="actsByRes"
            select="key('acts-by-feature', $feature-uri, $receptionEntities)/@rdf:about"/>
        <xsl:variable name="actsByInline"
            select="key('acts-by-feature2', $feature-uri, $receptionEntities)/@rdf:about"/>
        <xsl:variable name="actsByBacklink"
            select="key('by-about', $feature-uri, $receptionEntities)/intro:R17i_featureActualizedIn/(@rdf:resource | *[1]/@rdf:about)"/>
        <xsl:variable name="acts" as="xs:string*"
            select="distinct-values(($actsByRes, $actsByInline, $actsByBacklink))"/>

        <xsl:variable name="actsOnText" select="
                $acts[
                key('by-about', ., $receptionEntities)/intro:R18i_actualizationFoundOn/(@rdf:resource | *[1]/@rdf:about) = $text-uri
                ]"/>

        <xsl:sequence select="
                distinct-values(
                for $a in $actsOnText
                return
                    u:appellation-name(
                    normalize-space(
                    string((
                    key('by-about', $a, $receptionEntities)/rdfs:label[@xml:lang = $lang],
                    key('by-about', $a, $receptionEntities)/rdfs:label[@xml:lang = (if ($lang = 'en') then 'de' else 'en')],
                    key('by-about', $a, $receptionEntities)/rdfs:label
                    )[1])
                    )
                    )
                )[. != '']
                "/>
    </xsl:function>

    <xsl:template name="render-label-or-link">
        <xsl:param name="uri" as="xs:string?"/>
        <xsl:variable name="href" select="u:work-href($uri)"/>
        <xsl:variable name="label">
            <xsl:call-template name="label-of-uri">
                <xsl:with-param name="uri" select="$uri"/>
            </xsl:call-template>
        </xsl:variable>
        <xsl:choose>
            <xsl:when test="$href">
                <a href="{$href}">
                    <xsl:value-of select="normalize-space(string($label))"/>
                </a>
            </xsl:when>
            <xsl:otherwise>
                <xsl:value-of select="normalize-space(string($label))"/>
            </xsl:otherwise>
        </xsl:choose>
    </xsl:template>

    <xsl:template name="render-label-with-icon">
        <xsl:param name="uri" as="xs:string?"/>
        <xsl:variable name="label-rtf">
            <xsl:call-template name="label-of-uri">
                <xsl:with-param name="uri" select="$uri"/>
            </xsl:call-template>
        </xsl:variable>
        <xsl:variable name="label" select="normalize-space(string($label-rtf))"/>
        <xsl:variable name="href" select="u:work-href($uri)"/>

        <xsl:value-of select="$label"/>

        <xsl:if test="$href">
            <a href="{$href}" class="ext-link" target="_blank" rel="noopener"
                onclick="event.stopPropagation()" title="{i18n:t('Öffnen')}"> ↗ </a>
        </xsl:if>
    </xsl:template>


    <xsl:function name="u:common-uris" as="xs:string*">
        <xsl:param name="rel" as="element(intro:INT31_IntertextualRelation)"/>
        <xsl:variable name="sim" select="$rel/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)"/>
        <xsl:variable name="phr" select="$rel/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)"/>
        <xsl:sequence select="
                distinct-values((
                data($sim[matches(., '/feature/person_ref/')]),
                data($sim[matches(., '/feature/character/')]),
                data($sim[matches(., '/feature/place_ref/')]),
                data($sim[matches(., '/feature/work_ref/') or matches(., '/actualization/work_ref/')]),
                data($sim[matches(., '/feature/topos/')]),
                data($phr[matches(., '/textpassage/')]),
                data($sim[matches(., '/feature/motif/')]),
                data($sim[matches(., '/feature/topic/')]),
                data($sim[matches(., '/feature/plot/')])
                ))
                "/>
    </xsl:function>

    <xsl:function name="u:common-count" as="xs:integer">
        <xsl:param name="about" as="xs:string"/>
        <xsl:variable name="rel" select="key('by-about', $about, $receptionEntities)"/>
        <xsl:sequence select="count(u:common-uris($rel))"/>
    </xsl:function>

    <xsl:function name="u:commons" as="xs:string*">
        <xsl:param name="rel" as="element(intro:INT31_IntertextualRelation)"/>
        <xsl:param name="kind" as="xs:string"/>
        <xsl:variable name="sim" select="$rel/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)"/>
        <xsl:variable name="phr" select="$rel/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)"/>
        <xsl:choose>
            <xsl:when test="$kind = 'motifs'">
                <xsl:sequence select="distinct-values(data($sim[matches(., '/feature/motif/')]))"/>
            </xsl:when>
            <xsl:when test="$kind = 'topics'">
                <xsl:sequence select="distinct-values(data($sim[matches(., '/feature/topic/')]))"/>
            </xsl:when>
            <xsl:when test="$kind = 'topoi'">
                <xsl:sequence select="distinct-values(data($sim[matches(., '/feature/topos/')]))"/>
            </xsl:when>
            <xsl:when test="$kind = 'plots'">
                <xsl:sequence select="distinct-values(data($sim[matches(., '/feature/plot/')]))"/>
            </xsl:when>
            <xsl:when test="$kind = 'persons'">
                <xsl:sequence
                    select="distinct-values(data($sim[matches(., '/feature/person_ref/')]))"/>
            </xsl:when>
            <xsl:when test="$kind = 'characters'">
                <xsl:sequence
                    select="distinct-values(data($sim[matches(., '/feature/character/')]))"/>
            </xsl:when>
            <xsl:when test="$kind = 'places'">
                <xsl:sequence
                    select="distinct-values(data($sim[matches(., '/feature/place_ref/')]))"/>
            </xsl:when>
            <xsl:when test="$kind = 'works'">
                <xsl:variable name="worksRaw"
                    select="distinct-values(data($sim[matches(., '/feature/work_ref/') or matches(., '/actualization/work_ref/')]))"/>

                <xsl:variable name="textIds" as="xs:string*" select="
                        distinct-values(
                        for $t in data(($rel/intro:R13_hasReferringEntity | $rel/intro:R12_hasReferredToEntity)/(@rdf:resource | *[1]/@rdf:about))
                        return
                            u:work-id-any($t)
                        )"/>

                <xsl:sequence select="
                        $worksRaw
                        [not(u:is-sappho-work(.))]
                        [not(u:workref-target-id(.) = $textIds)]"/>
            </xsl:when>
            <xsl:when test="$kind = ('workpassages', 'workpassages-direct')">
                <xsl:variable name="textIds" as="xs:string*" select="
                        distinct-values(
                        for $t in data(($rel/intro:R13_hasReferringEntity | $rel/intro:R12_hasReferredToEntity)/(@rdf:resource | *[1]/@rdf:about))
                        return
                            u:work-id-any($t)
                        )"/>
                <xsl:variable name="passages" select="distinct-values(data($phr[matches(., '/textpassage/')]))"/>

                <xsl:sequence select="
                        if ($kind = 'workpassages-direct') then
                            $passages[u:passage-target-ids(.) = $textIds]
                        else
                            $passages[not(u:passage-target-ids(.) = $textIds)]"/>
            </xsl:when>
            <xsl:otherwise/>
        </xsl:choose>
    </xsl:function>

    <xsl:function name="u:any-common" as="xs:boolean">
        <xsl:param name="pairs" as="element(pair)*"/>
        <xsl:sequence select="
                some $p in $pairs
                    satisfies xs:integer($p/@common-count) gt 0"/>
    </xsl:function>

    <xsl:function name="u:passage-citing-texts" as="xs:string*">
        <xsl:param name="tp" as="xs:string"/>
        <xsl:variable name="node" select="key('by-about', $tp, $receptionEntities)"/>
        <xsl:variable name="citingIds" as="xs:string*" select="
                distinct-values(
                for $a in data($node/intro:R18_showsActualization/(@rdf:resource | */@rdf:about))
                return
                    replace($a, '^.*/(bibl_.+?)_work_.*$', '$1')
                )"/>
        <xsl:sequence select="
                distinct-values(
                data($node/intro:R30i_isTextPassageOf/(@rdf:resource | *[1]/@rdf:about))[replace(., '^.*/', '') = $citingIds]
                )"/>
    </xsl:function>

    <!-- quoted works -->
    <xsl:function name="u:passage-target-ids" as="xs:string*">
        <xsl:param name="tp" as="xs:string"/>
        <xsl:sequence select="
                distinct-values(
                for $a in data(key('by-about', $tp, $receptionEntities)/intro:R18_showsActualization/(@rdf:resource | */@rdf:about))
                return
                    for $t in data(key('by-about', $a, $receptionEntities)/ecrm:P67_refers_to/(@rdf:resource | *[1]/@rdf:about))
                    return
                        u:work-id-any($t)
                )"/>
    </xsl:function>

    <xsl:function name="u:act-target-bibl" as="xs:string?">
        <xsl:param name="act-uri" as="xs:string"/>
        <xsl:variable name="tokens">
            <xsl:analyze-string select="$act-uri" regex="bibl_(?:sappho_[0-9]+|[0-9a-f]+)">
                <xsl:matching-substring>
                    <i>
                        <xsl:value-of select="."/>
                    </i>
                </xsl:matching-substring>
            </xsl:analyze-string>
        </xsl:variable>
        <xsl:sequence select="($tokens/i)[last()]"/>
    </xsl:function>

    <xsl:function name="u:workref-feature" as="xs:string?">
        <xsl:param name="uri" as="xs:string"/>
        <xsl:variable name="featUris" select="
                key('by-about', $uri, $receptionEntities)
                /intro:R17_actualizesFeature/(@rdf:resource | *[1]/@rdf:about)"/>
        <xsl:sequence select="
                if (contains($uri, '/actualization/work_ref/')) then
                    string($featUris[1])
                else
                    $uri"/>
    </xsl:function>

    <xsl:function name="u:norm-label" as="xs:string">
        <xsl:param name="s" as="xs:string?"/>
        <xsl:variable name="t0" select="normalize-space(string($s))"/>
        <xsl:variable name="t1" select="lower-case(normalize-unicode($t0, 'NFKC'))"/>
        <xsl:variable name="t2" select="translate($t1, '&#x2019;&#x2018;`', '''')"/>
        <xsl:sequence select="replace($t2, '\s+', ' ')"/>
    </xsl:function>

    <xsl:function name="u:is-sappho-work" as="xs:boolean">
        <xsl:param name="uri" as="xs:string?"/>
        <xsl:sequence select="exists($uri) and matches($uri, 'sappho-?work', 'i')"/>
    </xsl:function>

    <!-- emit one category line if there are items -->
    <xsl:template name="emit-kind-list">
        <xsl:param name="rel" as="element(intro:INT31_IntertextualRelation)"/>
        <xsl:param name="kind" as="xs:string"/>
        <xsl:param name="sg" as="xs:string"/>
        <xsl:param name="pl" as="xs:string"/>

        <xsl:variable name="items" select="u:commons($rel, $kind)"/>
        <xsl:variable name="n" select="count($items)"/>
        <xsl:if test="$n &gt; 0">
            <div class="smaller-text indent">
                <strong>
                    <xsl:value-of select="u:sgpl($n, $sg, $pl)"/>
                </strong>
                <xsl:text> </xsl:text>
                <xsl:for-each select="$items">
                    <xsl:sort select="lower-case(u:label(.))"/>
                    <xsl:call-template name="render-label-or-link">
                        <xsl:with-param name="uri" select="."/>
                    </xsl:call-template>
                    <xsl:if test="position() != last()">, </xsl:if>
                </xsl:for-each>
            </div>
        </xsl:if>
    </xsl:template>

    <!-- work refs -->
    <xsl:template name="emit-work-lines">
        <xsl:param name="rel" as="element(intro:INT31_IntertextualRelation)"/>
        <xsl:param name="source-uri" as="xs:string"/>
        <xsl:param name="partner-uri" as="xs:string"/>

        <xsl:variable name="src-id" select="u:work-id-any($source-uri)"/>
        <xsl:variable name="dst-id" select="u:work-id-any($partner-uri)"/>

        <xsl:variable name="wr-uris" as="xs:string*" select="
                distinct-values((
                $rel/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/(feature|actualization)/work_ref/')],
                $rel/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/(feature|actualization)/work_ref/')]
                ))
                [not(u:is-sappho-work(.))]"/>

        <xsl:variable name="acts" as="xs:string*" select="
                distinct-values(
                for $u in $wr-uris
                return
                    if (contains($u, '/actualization/work_ref/')) then
                        $u
                    else
                        key('by-about', $u, $receptionEntities)/intro:R17i_featureActualizedIn/(@rdf:resource | *[1]/@rdf:about)
                )"/>

        <xsl:variable name="targets">
            <xsl:for-each select="$acts">
                <xsl:variable name="act" select="key('by-about', ., $receptionEntities)"/>
                <xsl:variable name="on"
                    select="($act/intro:R18i_actualizationFoundOn/(@rdf:resource | *[1]/@rdf:about)[matches(., '/expression/')])[1]"/>
                <xsl:for-each select="$act/ecrm:P67_refers_to/(@rdf:resource | *[1]/@rdf:about)">
                    <t on="{u:work-id-any(string($on))}" tgt="{u:work-id-any(.)}" tgturi="{.}"/>
                </xsl:for-each>
            </xsl:for-each>
        </xsl:variable>

        <xsl:variable name="srcTargets" select="distinct-values($targets/t[@on = $src-id]/@tgturi)"/>
        <xsl:variable name="dstTargets" select="distinct-values($targets/t[@on = $dst-id]/@tgturi)"/>

        <xsl:variable name="commonUri" select="
                distinct-values(
                $srcTargets[. = $dstTargets]
                [not(u:work-id-any(.) = ($src-id, $dst-id))]
                )"/>

        <xsl:variable name="directUri" as="xs:string*" select="
                distinct-values((
                if (some $t in $srcTargets
                    satisfies u:work-id-any($t) = $dst-id)
                then
                    $partner-uri
                else
                    (),
                if (some $t in $dstTargets
                    satisfies u:work-id-any($t) = $src-id)
                then
                    $source-uri
                else
                    ()
                ))"/>

        <xsl:variable name="nCommon" select="count($commonUri)"/>
        <xsl:if test="$nCommon &gt; 0">
            <div class="smaller-text indent">
                <strong>
                    <xsl:value-of
                        select="u:sgpl($nCommon, i18n:t('Gemeinsame Werkreferenz:'), i18n:t('Gemeinsame Werkreferenzen:'))"
                    />
                </strong>
                <xsl:text> </xsl:text>
                <xsl:for-each select="$commonUri">
                    <xsl:sort select="lower-case(u:work-label(.))"/>
                    <xsl:call-template name="render-label-or-link">
                        <xsl:with-param name="uri" select="."/>
                    </xsl:call-template>
                    <xsl:if test="position() != last()">, </xsl:if>
                </xsl:for-each>
            </div>
        </xsl:if>

        <xsl:variable name="nDirect" select="count($directUri)"/>
        <xsl:if test="$nDirect &gt; 0">
            <div class="smaller-text indent">
                <strong>
                    <xsl:value-of select="u:sgpl($nDirect, i18n:t('Werkreferenz:'), i18n:t('Werkreferenzen:'))"/>
                </strong>
                <xsl:text> </xsl:text>
                <xsl:for-each select="$directUri">
                    <xsl:sort select="lower-case(u:work-label(.))"/>
                    <xsl:call-template name="render-label-or-link">
                        <xsl:with-param name="uri" select="."/>
                    </xsl:call-template>
                    <xsl:if test="position() != last()">, </xsl:if>
                </xsl:for-each>
            </div>
        </xsl:if>
    </xsl:template>

    <!-- render one partner line -->
    <xsl:template name="render-pair">
        <xsl:param name="about" as="xs:string"/>
        <xsl:param name="partner" as="xs:string"/>
        <xsl:param name="partner-uri" as="xs:string"/>
        <xsl:param name="source-uri" as="xs:string"/>
        <xsl:param name="count" as="xs:integer"/>

        <xsl:variable name="rel" select="key('by-about', $about, $receptionEntities)"/>
        <xsl:variable name="cnt" select="$count"/>

        <xsl:if test="$cnt &gt; 0">
            <xsl:variable name="cmt"
                select="normalize-space(($rel/rdfs:comment[@xml:lang = $lang], $rel/rdfs:comment)[1])"/>

            <li>
                <details>
                    <summary>
                        <span class="leaf">
                            <xsl:value-of select="i18n:t('Intertextuelle Beziehung mit ')"/>
                            <xsl:choose>
                                <xsl:when test="matches($partner, '^Fragment\s', 'i')">
                                    <xsl:value-of select="$partner"/>
                                </xsl:when>
                                <xsl:otherwise>
                                    <xsl:text>»</xsl:text>
                                    <xsl:value-of select="$partner"/>
                                    <xsl:text>«</xsl:text>
                                </xsl:otherwise>
                            </xsl:choose>
                            <xsl:call-template name="link-icon">
                                <xsl:with-param name="uri" select="$partner-uri"/>
                            </xsl:call-template>
                            <xsl:text> (</xsl:text>
                            <xsl:value-of select="$cnt"/>
                            <xsl:value-of
                                select="u:sgpl($cnt, i18n:t(' Gemeinsamkeit'), i18n:t(' Gemeinsamkeiten'))"/>
                            <xsl:text>)</xsl:text>
                        </span>
                    </summary>

                    <template data-lazy="">
                        <xsl:if test="$cmt != ''">
                            <div class="skos-note smaller-text indent">
                                <xsl:value-of select="$cmt"/>
                            </div>
                        </xsl:if>

                        <xsl:call-template name="emit-kind-list">
                            <xsl:with-param name="rel" select="$rel"/>
                            <xsl:with-param name="kind" select="'motifs'"/>
                            <xsl:with-param name="sg" select="i18n:t('Gemeinsames Motiv:')"/>
                            <xsl:with-param name="pl" select="i18n:t('Gemeinsame Motive:')"/>
                        </xsl:call-template>

                        <xsl:call-template name="emit-kind-list">
                            <xsl:with-param name="rel" select="$rel"/>
                            <xsl:with-param name="kind" select="'topics'"/>
                            <xsl:with-param name="sg" select="i18n:t('Gemeinsames Thema:')"/>
                            <xsl:with-param name="pl" select="i18n:t('Gemeinsame Themen:')"/>
                        </xsl:call-template>

                        <xsl:call-template name="emit-kind-list">
                            <xsl:with-param name="rel" select="$rel"/>
                            <xsl:with-param name="kind" select="'plots'"/>
                            <xsl:with-param name="sg" select="i18n:t('Gemeinsamer Stoff:')"/>
                            <xsl:with-param name="pl" select="i18n:t('Gemeinsame Stoffe:')"/>
                        </xsl:call-template>

                        <xsl:call-template name="emit-kind-list">
                            <xsl:with-param name="rel" select="$rel"/>
                            <xsl:with-param name="kind" select="'persons'"/>
                            <xsl:with-param name="sg" select="i18n:t('Gemeinsame Personenreferenz:')"/>
                            <xsl:with-param name="pl" select="i18n:t('Gemeinsame Personenreferenzen:')"/>
                        </xsl:call-template>

                        <xsl:call-template name="emit-kind-list">
                            <xsl:with-param name="rel" select="$rel"/>
                            <xsl:with-param name="kind" select="'characters'"/>
                            <xsl:with-param name="sg" select="i18n:t('Gemeinsame Figur:')"/>
                            <xsl:with-param name="pl" select="i18n:t('Gemeinsame Figuren:')"/>
                        </xsl:call-template>

                        <xsl:call-template name="emit-kind-list">
                            <xsl:with-param name="rel" select="$rel"/>
                            <xsl:with-param name="kind" select="'places'"/>
                            <xsl:with-param name="sg" select="i18n:t('Gemeinsame Ortsreferenz:')"/>
                            <xsl:with-param name="pl" select="i18n:t('Gemeinsame Ortsreferenzen:')"/>
                        </xsl:call-template>

                        <xsl:call-template name="emit-work-lines">
                            <xsl:with-param name="rel" select="$rel"/>
                            <xsl:with-param name="source-uri" select="$source-uri"/>
                            <xsl:with-param name="partner-uri" select="$partner-uri"/>
                        </xsl:call-template>

                        <xsl:call-template name="emit-kind-list">
                            <xsl:with-param name="rel" select="$rel"/>
                            <xsl:with-param name="kind" select="'workpassages'"/>
                            <xsl:with-param name="sg" select="i18n:t('Gemeinsames Zitat:')"/>
                            <xsl:with-param name="pl" select="i18n:t('Gemeinsame Zitate:')"/>
                        </xsl:call-template>

                        <xsl:call-template name="emit-kind-list">
                            <xsl:with-param name="rel" select="$rel"/>
                            <xsl:with-param name="kind" select="'workpassages-direct'"/>
                            <xsl:with-param name="sg" select="i18n:t('Zitat:')"/>
                            <xsl:with-param name="pl" select="i18n:t('Zitate:')"/>
                        </xsl:call-template>

                        <xsl:call-template name="emit-kind-list">
                            <xsl:with-param name="rel" select="$rel"/>
                            <xsl:with-param name="kind" select="'topoi'"/>
                            <xsl:with-param name="sg" select="i18n:t('Gemeinsamer Topos:')"/>
                            <xsl:with-param name="pl" select="i18n:t('Gemeinsame Topoi:')"/>
                        </xsl:call-template>
                    </template>
                </details>
            </li>
        </xsl:if>
    </xsl:template>

    <!-- link icons for intertexts -->
    <xsl:template name="link-icon">
        <xsl:param name="uri" as="xs:string?"/>
        <xsl:variable name="href" select="u:work-href($uri)"/>
        <xsl:if test="$href">
            <a href="{$href}" class="ext-link" target="_blank" rel="noopener"
                onclick="event.stopPropagation()" title="{i18n:t('Öffnen')}"> ↗ </a>
        </xsl:if>
    </xsl:template>

    <!-- counter -->
    <xsl:template name="emit-count">
        <xsl:param name="n" as="xs:integer"/>
        <xsl:text> (</xsl:text>
        <xsl:value-of select="$n"/>
        <xsl:value-of select="u:sgpl($n, i18n:t(' Vorkommnis'), i18n:t(' Vorkommnisse'))"/>
        <xsl:text>)</xsl:text>
    </xsl:template>

    <!-- occTexts -->
    <xsl:function name="u:occ-texts-for-feature" as="xs:string*">
        <xsl:param name="feature-uri" as="xs:string"/>
        <xsl:param name="all-rels" as="element(intro:INT31_IntertextualRelation)*"/>

        <xsl:variable name="actsOfFeat" as="xs:string*" select="
                distinct-values((
                key('acts-by-feature', $feature-uri, $receptionEntities)/@rdf:about,
                key('acts-by-feature2', $feature-uri, $receptionEntities)/@rdf:about,
                key('by-about', $feature-uri, $receptionEntities)/intro:R17i_featureActualizedIn/(@rdf:resource | *[1]/@rdf:about)
                ))"/>
        <xsl:variable name="textsViaActs" as="xs:string*" select="
                distinct-values(
                key('by-about', $actsOfFeat, $receptionEntities)
                /intro:R18i_actualizationFoundOn/(@rdf:resource | *[1]/@rdf:about)[matches(., '/bibl_')]
                )"/>

        <xsl:variable name="occRels"
            select="$all-rels[intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about) = $feature-uri]"/>
        <xsl:variable name="textsViaRels" as="xs:string*" select="
                distinct-values(data(
                $occRels/(intro:R13_hasReferringEntity | intro:R12_hasReferredToEntity)/(@rdf:resource | *[1]/@rdf:about)
                ))[matches(., '/bibl_')]"/>

        <xsl:sequence select="distinct-values(($textsViaActs, $textsViaRels))"/>
    </xsl:function>

    <!-- statistics -->
    <xsl:template name="emit-right-barchart">
        <xsl:param name="rels" as="element(intro:INT31_IntertextualRelation)*"/>
        <xsl:param name="items" as="xs:string*"/>
        <xsl:param name="kind" as="xs:string"/>
        <xsl:param name="chart-id" as="xs:string"/>
        <xsl:param name="chart-title" as="xs:string"/>
        <xsl:param name="top" as="xs:integer" select="10"/>

        <xsl:variable name="limited" as="element(item)*">
            <xsl:choose>

                <xsl:when test="$kind = 'works'">
                    <xsl:variable name="itemsWithCounts">
                        <xsl:for-each-group select="$items" group-by="
                                if (u:work-id-any(.))
                                then
                                    u:work-id-any(.)
                                else
                                    u:norm-label(u:work-label(.))
                                ">
                            <xsl:variable name="grp" select="current-group()"/>
                            <xsl:variable name="disp" select="u:work-label($grp[1])"/>

                            <xsl:variable name="occRels" select="
                                    $rels[
                                    intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about) = $grp
                                    or intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about) = $grp
                                    ]"/>
                            <xsl:variable name="occTexts_rel" select="
                                    distinct-values(
                                    data($occRels/(intro:R13_hasReferringEntity | intro:R12_hasReferredToEntity)/(@rdf:resource | *[1]/@rdf:about))
                                    )"/>

                            <xsl:variable name="actsByRes"
                                select="key('acts-by-feature', $grp, $receptionEntities)/@rdf:about"/>
                            <xsl:variable name="actsByInline"
                                select="key('acts-by-feature2', $grp, $receptionEntities)/@rdf:about"/>
                            <xsl:variable name="actsByBacklink"
                                select="key('by-about', $grp, $receptionEntities)/intro:R17i_featureActualizedIn/(@rdf:resource | *[1]/@rdf:about)"/>
                            <xsl:variable name="actsOfFeat" as="xs:string*"
                                select="distinct-values(($actsByRes, $actsByInline, $actsByBacklink))"/>

                            <xsl:variable name="occTexts_r18" as="xs:string*" select="
                                    distinct-values(
                                    key('by-about', $actsOfFeat, $receptionEntities)/intro:R18i_actualizationFoundOn/(@rdf:resource | *[1]/@rdf:about)
                                    )"/>

                            <xsl:variable name="occTexts" as="xs:string*"
                                select="distinct-values(($occTexts_rel, $occTexts_r18)[matches(., '/bibl_')])"/>

                            <item name="{u:label($grp[1])}" display="{$disp}" n="{count($occTexts)}"
                            />
                        </xsl:for-each-group>
                    </xsl:variable>

                    <xsl:variable name="topItems" as="element(item)*">
                        <xsl:perform-sort select="$itemsWithCounts/item[@n &gt; 0]">
                            <xsl:sort select="number(@n)" data-type="number" order="descending"/>
                            <xsl:sort select="lower-case(@display)"/>
                        </xsl:perform-sort>
                    </xsl:variable>

                    <xsl:sequence select="$topItems[position() &lt;= $top]"/>
                </xsl:when>

                <xsl:when test="$kind = 'workpassages'">
                    <xsl:variable name="itemsWithCounts">
                        <xsl:for-each-group select="$items" group-by="u:norm-label(u:label(.))">
                            <xsl:variable name="grp" select="current-group()"/>
                            <xsl:variable name="best" select="$grp[1]"/>
                            <xsl:variable name="occTexts" as="xs:string*" select="
                                    distinct-values(
                                    for $tp in $grp
                                    return
                                        u:passage-citing-texts($tp)
                                    )"/>
                            <item name="{u:label($best)}" display="{u:label($best)}"
                                n="{count($occTexts)}"/>
                        </xsl:for-each-group>
                    </xsl:variable>

                    <xsl:variable name="topItems" as="element(item)*">
                        <xsl:perform-sort select="$itemsWithCounts/item[@n &gt; 0]">
                            <xsl:sort select="number(@n)" data-type="number" order="descending"/>
                            <xsl:sort select="lower-case(@display)"/>
                        </xsl:perform-sort>
                    </xsl:variable>

                    <xsl:sequence select="$topItems[position() &lt;= $top]"/>
                </xsl:when>

                <xsl:otherwise>
                    <xsl:variable name="itemsWithCounts">
                        <xsl:for-each select="$items">
                            <xsl:variable name="this" select="."/>
                            <xsl:variable name="occTexts" as="xs:string*"
                                select="u:occ-texts-for-feature($this, $rels)"/>
                            <item name="{u:label($this)}" display="{u:label($this)}"
                                n="{count($occTexts)}"/>
                        </xsl:for-each>
                    </xsl:variable>
                    <xsl:variable name="topItems" as="element(item)*">
                        <xsl:perform-sort select="$itemsWithCounts/item[@n &gt; 0]">
                            <xsl:sort select="number(@n)" data-type="number" order="descending"/>
                            <xsl:sort select="lower-case(@display)"/>
                        </xsl:perform-sort>
                    </xsl:variable>
                    <xsl:sequence select="$topItems[position() &lt;= $top]"/>
                </xsl:otherwise>
            </xsl:choose>
        </xsl:variable>

        <div class="wikidata-right">
            <div id="{$chart-id}" class="skos-chart" data-chart="bar" aria-label="{$chart-title}"/>
            <script type="application/json" id="{$chart-id}-data">{
                "title": "<xsl:value-of select="u:json-escape($chart-title)"/>",
                "seriesName": "<xsl:value-of select="i18n:t('Top Vorkommnisse')"/>",
                "data": [
                <xsl:for-each select="$limited">
                    {
                    "name": "<xsl:value-of select="u:json-escape(string((@display, @name)[1]))"/>",
                    "y": <xsl:value-of select="@n"/>
                    }<xsl:if test="position() != last()">,</xsl:if>
                </xsl:for-each>
                ]
                }</script>
        </div>
    </xsl:template>

    <!-- JSON escapes -->
    <xsl:function name="u:json-escape" as="xs:string">
        <xsl:param name="s" as="xs:string?"/>
        <xsl:variable name="t0" select="string($s)"/>
        <xsl:variable name="t1" select="replace($t0, '\\', '\\\\')"/>
        <xsl:variable name="t2" select="replace($t1, '[&quot;]', '\\&quot;')"/>
        <xsl:variable name="t3" select="replace($t2, '&#13;', '\\r')"/>
        <xsl:variable name="t4" select="replace($t3, '&#10;', '\\n')"/>
        <xsl:variable name="t5" select="replace($t4, '&#9;', '\\t')"/>
        <xsl:sequence select="$t5"/>
    </xsl:function>

    <!-- intertextual relationships -->

    <xsl:template match="/" mode="intertexts">

        <xsl:variable name="rels_all" select="$receptionEntities//intro:INT31_IntertextualRelation"/>

        <xsl:variable name="rels" select="$rels_all[intro:R22i_relationIsBasedOnSimilarity]"/>

        <xsl:variable name="rels_frag"
            select="$rels_all[matches(@rdf:about, 'bibl_sappho_.*bibl_sappho_')]"/>
        <xsl:variable name="rels_recep"
            select="$rels_all[matches(@rdf:about, 'bibl_sappho_') and not(matches(@rdf:about, 'bibl_sappho_.*bibl_sappho_'))]"/>
        <xsl:variable name="rels_none" select="$rels_all[not(matches(@rdf:about, 'bibl_sappho_'))]"/>

        <!-- frag ↔ frag -->
        <xsl:variable name="pairs_frag" as="element(pair)*">
            <xsl:for-each select="$rels_frag">
                <xsl:variable name="relAbout" select="string(@rdf:about)"/>
                <xsl:variable name="cc" as="xs:integer" select="count(u:common-uris(.))"/>
                <xsl:variable name="allUris" as="xs:string*" select="
                        (
                        data(intro:R13_hasReferringEntity/(@rdf:resource | *[1]/@rdf:about)),
                        data(intro:R12_hasReferredToEntity/(@rdf:resource | *[1]/@rdf:about)),
                        data(intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/expression/')]))"/>
                <xsl:variable name="fragUris" as="xs:string*"
                    select="$allUris[matches(., '/bibl_sappho_')]"/>

                <xsl:for-each select="distinct-values($fragUris)">
                    <xsl:variable name="guri" select="."/>
                    <xsl:variable name="glabel" select="u:label($guri)"/>
                    <xsl:for-each select="distinct-values($fragUris[. gt $guri])">
                        <xsl:variable name="puri" select="."/>
                        <pair group="{$glabel}" group-uri="{$guri}" partner="{u:label($puri)}"
                            partner-uri="{$puri}" about="{$relAbout}" common-count="{$cc}"/>
                    </xsl:for-each>
                </xsl:for-each>
            </xsl:for-each>
        </xsl:variable>

        <!-- recep ↔ frag -->
        <xsl:variable name="pairs_recep" as="element(pair)*">
            <xsl:for-each select="$rels_recep">
                <xsl:variable name="relAbout" select="string(@rdf:about)"/>
                <xsl:variable name="cc" as="xs:integer" select="count(u:common-uris(.))"/>
                <xsl:variable name="allUris" as="xs:string*" select="
                        (
                        data(intro:R13_hasReferringEntity/(@rdf:resource | *[1]/@rdf:about)),
                        data(intro:R12_hasReferredToEntity/(@rdf:resource | *[1]/@rdf:about)),
                        data(intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/expression/')]))"/>
                <xsl:variable name="fragUris" as="xs:string*"
                    select="$allUris[matches(., '/bibl_sappho_')]"/>
                <xsl:variable name="nonFragUris" as="xs:string*"
                    select="$allUris[not(matches(., '/bibl_sappho_'))]"/>

                <xsl:for-each select="distinct-values($nonFragUris)">
                    <xsl:variable name="guri" select="."/>
                    <xsl:variable name="glabel" select="u:label($guri)"/>
                    <xsl:for-each select="distinct-values($fragUris)">
                        <xsl:variable name="puri" select="."/>
                        <pair group="{$glabel}" group-uri="{$guri}" partner="{u:label($puri)}"
                            partner-uri="{$puri}" about="{$relAbout}" common-count="{$cc}"/>
                    </xsl:for-each>
                </xsl:for-each>
            </xsl:for-each>
        </xsl:variable>

        <!-- recep ↔ recep -->
        <xsl:variable name="pairs_none" as="element(pair)*">
            <xsl:for-each select="$rels_none">
                <xsl:variable name="relAbout" select="string(@rdf:about)"/>
                <xsl:variable name="cc" as="xs:integer" select="count(u:common-uris(.))"/>
                <xsl:variable name="allUris" as="xs:string*" select="
                        (
                        data(intro:R13_hasReferringEntity/(@rdf:resource | *[1]/@rdf:about)),
                        data(intro:R12_hasReferredToEntity/(@rdf:resource | *[1]/@rdf:about)),
                        data(intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/expression/')]))"/>
                <xsl:variable name="nonFragUris" as="xs:string*"
                    select="$allUris[not(matches(., '/bibl_sappho_'))]"/>

                <xsl:for-each select="distinct-values($nonFragUris)">
                    <xsl:variable name="guri" select="."/>
                    <xsl:variable name="glabel" select="u:label($guri)"/>
                    <xsl:for-each select="distinct-values($nonFragUris[. gt $guri])">
                        <xsl:variable name="puri" select="."/>
                        <pair group="{$glabel}" group-uri="{$guri}" partner="{u:label($puri)}"
                            partner-uri="{$puri}" about="{$relAbout}" common-count="{$cc}"/>
                    </xsl:for-each>
                </xsl:for-each>
            </xsl:for-each>
        </xsl:variable>

        <!-- aggregation -->
        <xsl:variable name="pairs_all" select="($pairs_frag, $pairs_recep, $pairs_none)"/>
        <xsl:variable name="pairs_filtered" select="$pairs_all[xs:integer(@common-count) &gt; 0]"/>

        <xsl:variable name="nodeUris"
            select="distinct-values(($pairs_filtered/@group-uri, $pairs_filtered/@partner-uri))"/>

        <xsl:variable name="nodes" as="element(node)*">
            <xsl:for-each select="$nodeUris">
                <node uri="{.}" label="{u:label(.)}" href="{u:work-href(.)}" kind="{
                        if (matches(., '/bibl_sappho_')) then
                            'frag'
                        else
                            'recep'}"/>
            </xsl:for-each>
        </xsl:variable>

        <xsl:variable name="edges_agg">
            <xsl:for-each-group select="$pairs_filtered" group-by="
                    if (@group-uri &lt;= @partner-uri)
                    then
                        concat(@group-uri, '|', @partner-uri)
                    else
                        concat(@partner-uri, '|', @group-uri)">
                <xsl:variable name="first" select="current-group()[1]"/>
                <xsl:variable name="a" select="string($first/@group-uri)"/>
                <xsl:variable name="b" select="string($first/@partner-uri)"/>
                <xsl:variable name="source" select="
                        if ($a &lt;= $b) then
                            $a
                        else
                            $b"/>
                <xsl:variable name="target" select="
                        if ($a &lt;= $b) then
                            $b
                        else
                            $a"/>
                <edge s="{$source}" t="{$target}"
                    w="{sum(for $p in current-group() return xs:integer($p/@common-count))}"/>
            </xsl:for-each-group>
        </xsl:variable>

        <!-- json -->
        <xsl:result-document
            href="../data/json/{if ($lang = 'en') then 'itx-graph-data-en.json' else 'itx-graph-data.json'}"
            method="text" encoding="UTF-8"
            >{ "nodes": [ <xsl:for-each select="$nodes">
                <xsl:sort select="lower-case(@label)"/> { "id": "<xsl:value-of
                    select="u:json-escape(@uri)"/>", "label": "<xsl:value-of
                    select="u:json-escape(@label)"/>", "href": <xsl:choose>
                    <xsl:when test="string(@href) != ''">"<xsl:value-of
                            select="u:json-escape(@href)"/>"</xsl:when>
                    <xsl:otherwise>null</xsl:otherwise>
                </xsl:choose>, "kind": "<xsl:value-of select="@kind"/>" }<xsl:if
                    test="position() != last()">,</xsl:if>
            </xsl:for-each> ], "edges": [ <xsl:for-each select="$edges_agg/edge[@w &gt; 0]"> {
                "source": "<xsl:value-of select="u:json-escape(@s)"/>", "target": "<xsl:value-of
                    select="u:json-escape(@t)"/>", "weight": <xsl:value-of select="@w"/> }<xsl:if
                    test="position() != last()">,</xsl:if>
            </xsl:for-each> ] }</xsl:result-document>

        <!-- html -->
        <xsl:result-document href="../html/{i18n:href('intertexte.html')}" method="html">
            <html lang="{$lang}">
                <head>
                    <xsl:call-template name="html_head">
                        <xsl:with-param name="html_title" select="i18n:t('Intertextuelle Beziehungen')"/>
                        <xsl:with-param name="html_description"
                            select="i18n:t('Intertextuelle Beziehungen zwischen Sappho-Fragmenten und deutschsprachigen Rezeptionszeugnissen.')"/>
                        <xsl:with-param name="current_page" select="i18n:href('intertexte.html')"/>
                    </xsl:call-template>
                    <script type="module" src="./js/intertexts-network.js"/>
                    <script src="./js/details-lazy.js" defer="defer"/>
                </head>
                <body class="page">
                    <div class="hfeed site" id="page">
                        <xsl:call-template name="nav_bar">
                            <xsl:with-param name="current_page" select="i18n:href('intertexte.html')"/>
                        </xsl:call-template>

                        <div class="container-fluid">
                            <div class="card">
                                <div class="card-header">
                                    <h1><xsl:value-of select="i18n:t('Intertextuelle Beziehungen')"/></h1>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('Alle (im weitesten Sinne) intertextuellen Beziehungen zwischen Sappho-Fragmenten und den exemplarisch analysierten Rezeptionszeugnissen sowie zwischen Fragmenten und Rezeptionszeugnissen untereinander.')"
                                        /></p>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('Mehr Informationen zur exemplarischen Analyse sind ')"
                                        /><a href="{i18n:href('analyse.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' zu finden. Statistische Auswertungen werden ')"
                                        /><a href="{i18n:href('statistik.html')}"
                                            ><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' aufbereitet; eine Netzwerkvisualisierung aller Daten ist ')"
                                        /><a href="{i18n:href('netzwerk.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' verfügbar.')"/></p>
                                    <div class="graph-toolbar">
                                        <label class="gewicht-slider"><xsl:value-of select="i18n:t('Gewicht')"/> <input
                                                id="edge-threshold" type="range" min="2" max="20"
                                                value="2" step="1"/>
                                        </label>
                                        <br/>
                                        <span class="graph-legend">
                                            <span class="dot dot-frag"/> <xsl:value-of select="i18n:t('Fragment (Sappho)')"/> <br/>
                                            <span class="dot dot-recep"/> <xsl:value-of select="i18n:t('Rezeptionszeugnis')"/> </span>
                                    </div>
                                </div>

                                <div class="card-body">
                                    <div id="itx-graph" class="big-graph"
                                        data-src="https://cdn.jsdelivr.net/gh/laurauntner/sappho-digital@main/data/json/{if ($lang = 'en') then 'itx-graph-data-en.json' else 'itx-graph-data.json'}"/>

                                    <span class="graph-legend"><xsl:value-of
                                            select="i18n:t('Hier werden nur die k stärksten Verbindungen pro Knoten sowie ein verbindender Maximum-Spanning-Tree visualisiert (Standard: k = 2).')"
                                        /></span>
                                </div>
                            </div>
                        </div>

                        <div class="container-fluid">
                            <div class="card" style="margin-top: 0px !important">
                                <div class="card-body skos-wrap">
                                    <ul class="skos-tree">
                                        <!-- frag ↔ frag -->
                                        <li>
                                            <details>
                                                <summary class="has-children"><xsl:value-of
                                                  select="i18n:t('Intertextuelle Beziehungen zwischen Sappho-Fragmenten')"/></summary>
                                                <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each-group select="$pairs_frag"
                                                  group-by="@group-uri">
                                                  <xsl:sort select="lower-case(@group[1])"/>
                                                  <xsl:sort select="@group-uri"/>
                                                  <xsl:if test="u:any-common(current-group())">
                                                  <li>
                                                  <details>
                                                  <summary class="has-children">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri"
                                                  select="string((current-group()[1]/@group-uri)[1])"
                                                  />
                                                  </xsl:call-template>
                                                  </summary>
                                                  <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each-group select="current-group()"
                                                  group-by="@partner-uri">
                                                  <xsl:sort data-type="number" order="descending"
                                                  select="max(current-group()/xs:integer(@common-count))"/>
                                                  <xsl:call-template name="render-pair">
                                                  <xsl:with-param name="about"
                                                  select="string((current-group()[1]/@about)[1])"/>
                                                  <xsl:with-param name="partner" select="@partner"/>
                                                  <xsl:with-param name="partner-uri"
                                                  select="string((current-group()[1]/@partner-uri)[1])"/>
                                                  <xsl:with-param name="source-uri"
                                                  select="string((current-group()[1]/@group-uri)[1])"/>
                                                  <xsl:with-param name="count"
                                                  select="xs:integer((current-group()[1]/@common-count)[1])"
                                                  />
                                                  </xsl:call-template>
                                                  </xsl:for-each-group>
                                                  </ul>
                                                  </div>
                                                  </template>
                                                  </details>
                                                  </li>
                                                  </xsl:if>
                                                  </xsl:for-each-group>
                                                  </ul>
                                                  </div>
                                                </template>
                                            </details>
                                        </li>

                                        <!-- recep ↔ frag -->
                                        <li>
                                            <details>
                                                <summary class="has-children"><xsl:value-of
                                                  select="i18n:t('Intertextuelle Beziehungen zwischen Rezeptionszeugnissen und Sappho-Fragmenten')"/></summary>
                                                <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each-group select="$pairs_recep"
                                                  group-by="@group-uri">
                                                  <xsl:sort select="lower-case(@group[1])"/>
                                                  <xsl:sort select="@group-uri"/>
                                                  <xsl:if test="u:any-common(current-group())">
                                                  <li>
                                                  <details>
                                                  <summary class="has-children">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri"
                                                  select="string((current-group()[1]/@group-uri)[1])"
                                                  />
                                                  </xsl:call-template>
                                                  </summary>
                                                  <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each-group select="current-group()"
                                                  group-by="@partner-uri">
                                                  <xsl:sort data-type="number" order="descending"
                                                  select="max(current-group()/xs:integer(@common-count))"/>
                                                  <xsl:call-template name="render-pair">
                                                  <xsl:with-param name="about"
                                                  select="string((current-group()[1]/@about)[1])"/>
                                                  <xsl:with-param name="partner" select="@partner"/>
                                                  <xsl:with-param name="partner-uri"
                                                  select="string((current-group()[1]/@partner-uri)[1])"/>
                                                  <xsl:with-param name="source-uri"
                                                  select="string((current-group()[1]/@group-uri)[1])"/>
                                                  <xsl:with-param name="count"
                                                  select="xs:integer((current-group()[1]/@common-count)[1])"
                                                  />
                                                  </xsl:call-template>
                                                  </xsl:for-each-group>
                                                  </ul>
                                                  </div>
                                                  </template>
                                                  </details>
                                                  </li>
                                                  </xsl:if>
                                                  </xsl:for-each-group>
                                                  </ul>
                                                  </div>
                                                </template>
                                            </details>
                                        </li>

                                        <!-- recep ↔ recep -->
                                        <li>
                                            <details>
                                                <summary class="has-children"><xsl:value-of
                                                  select="i18n:t('Intertextuelle Beziehungen zwischen Rezeptionszeugnissen')"/></summary>
                                                <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each-group select="$pairs_none"
                                                  group-by="@group-uri">
                                                  <xsl:sort select="lower-case(@group[1])"/>
                                                  <xsl:sort select="@group-uri"/>
                                                  <xsl:if test="u:any-common(current-group())">
                                                  <li>
                                                  <details>
                                                  <summary class="has-children">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri"
                                                  select="string((current-group()[1]/@group-uri)[1])"
                                                  />
                                                  </xsl:call-template>
                                                  </summary>
                                                  <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each-group select="current-group()"
                                                  group-by="@partner-uri">
                                                  <xsl:sort data-type="number" order="descending"
                                                  select="max(current-group()/xs:integer(@common-count))"/>
                                                  <xsl:call-template name="render-pair">
                                                  <xsl:with-param name="about"
                                                  select="string((current-group()[1]/@about)[1])"/>
                                                  <xsl:with-param name="partner" select="@partner"/>
                                                  <xsl:with-param name="partner-uri"
                                                  select="string((current-group()[1]/@partner-uri)[1])"/>
                                                  <xsl:with-param name="source-uri"
                                                  select="string((current-group()[1]/@group-uri)[1])"/>
                                                  <xsl:with-param name="count"
                                                  select="xs:integer((current-group()[1]/@common-count)[1])"
                                                  />
                                                  </xsl:call-template>
                                                  </xsl:for-each-group>
                                                  </ul>
                                                  </div>
                                                  </template>
                                                  </details>
                                                  </li>
                                                  </xsl:if>
                                                  </xsl:for-each-group>
                                                  </ul>
                                                  </div>
                                                </template>
                                            </details>
                                        </li>

                                    </ul>
                                </div>
                            </div>
                        </div>

                        <xsl:call-template name="html_footer"/>
                    </div>

                </body>
            </html>
        </xsl:result-document>
    </xsl:template>

    <!-- features -->

    <xsl:template match="/" mode="features">
        <xsl:variable name="rels" select="$receptionEntities//intro:INT31_IntertextualRelation"/>

        <xsl:variable name="u_person_refs" select="
                distinct-values((
                $rels/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/person_ref/')],
                $rels/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/person_ref/')],
                $receptionEntities//intro:INT2_ActualizationOfFeature
                /intro:R17_actualizesFeature/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/person_ref/')]
                ))"/>
        <xsl:variable name="u_characters" select="
                distinct-values((
                $rels/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/character/')],
                $rels/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/character/')],
                $receptionEntities//intro:INT2_ActualizationOfFeature
                /intro:R17_actualizesFeature/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/character/')]
                ))"/>
        <xsl:variable name="u_places" select="
                distinct-values((
                $rels/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/place_ref/')],
                $rels/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/place_ref/')],
                $receptionEntities//intro:INT2_ActualizationOfFeature
                /intro:R17_actualizesFeature/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/place_ref/')]
                ))"/>
        <xsl:variable name="u_works" select="
                distinct-values((
                $rels/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/work_ref/')],
                $rels/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/work_ref/')],
                $receptionEntities//intro:INT2_ActualizationOfFeature/intro:R17_actualizesFeature/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/work_ref/')],
                $receptionEntities//intro:INT2_ActualizationOfFeature/intro:R17_actualizesFeature/*/@rdf:about[matches(., '/feature/work_ref/')]
                ))
                [not(u:is-sappho-work(.))]
                "/>
        <xsl:variable name="u_work_passages" as="xs:string*" select="
                distinct-values(
                $receptionEntities//intro:INT21_TextPassage[@rdf:about[matches(., '/textpassage/textpassage_')]]/@rdf:about
                )
                "/>
        <xsl:variable name="u_motifs" select="
                distinct-values((
                $rels/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/motif/')],
                $rels/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/motif/')],
                $receptionEntities//intro:INT2_ActualizationOfFeature
                /intro:R17_actualizesFeature/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/motif/')]
                ))"/>
        <xsl:variable name="u_topics" select="
                distinct-values((
                $rels/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/topic/')],
                $rels/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/topic/')],
                $receptionEntities//intro:INT2_ActualizationOfFeature
                /intro:R17_actualizesFeature/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/topic/')]
                ))"/>
        <xsl:variable name="u_topoi" as="xs:string*" select="
                distinct-values((
                $rels/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/topos/')],
                $rels/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/topos/')],
                $receptionEntities//intro:INT2_ActualizationOfFeature
                /intro:R17_actualizesFeature/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/topos/')]
                ))"/>
        <xsl:variable name="u_plots" select="
                distinct-values((
                $rels/intro:R22i_relationIsBasedOnSimilarity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/plot/')],
                $rels/intro:R24_hasRelatedEntity/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/plot/')],
                $receptionEntities//intro:INT2_ActualizationOfFeature
                /intro:R17_actualizesFeature/(@rdf:resource | *[1]/@rdf:about)[matches(., '/feature/plot/')]
                ))"/>

        <!-- references to persons -->
        <xsl:result-document href="../html/{i18n:href('personen.html')}">
            <html lang="{$lang}">
                <head>
                    <xsl:call-template name="html_head">
                        <xsl:with-param name="html_title" select="i18n:t('Personenreferenzen und Figuren')"
                        />
                        <xsl:with-param name="html_description"
                            select="i18n:t('Personenreferenzen und Figuren in Sappho-Fragmenten und deutschsprachigen Rezeptionszeugnissen.')"/>
                        <xsl:with-param name="current_page" select="i18n:href('personen.html')"/>
                    </xsl:call-template>
                    <script src="https://code.highcharts.com/highcharts.js"/>
                    <script src="./js/feature-statistics.js"/>
                    <script src="./js/details-lazy.js" defer="defer"/>
                </head>

                <body class="page">
                    <div class="hfeed site" id="page">
                        <xsl:call-template name="nav_bar">
                            <xsl:with-param name="current_page" select="i18n:href('personen.html')"/>
                        </xsl:call-template>

                        <div class="container-fluid">
                            <div class="card">
                                <div class="card-header">
                                    <h1><xsl:value-of select="i18n:t('Personenreferenzen und Figuren')"/></h1>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('… in den exemplarisch analysierten Rezeptionszeugnissen und Sappho-Fragmenten.')"
                                        /></p>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('Für eine hierarchische Ansicht siehe das ')"
                                        /><a href="{i18n:href('vokabular.html')}"><xsl:value-of select="i18n:t('Vokabular')"/></a><xsl:value-of
                                            select="i18n:t('. Mehr Informationen zur exemplarischen Analyse sind ')"
                                        /><a href="{i18n:href('analyse.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' zu finden. Statistische Auswertungen werden ')"
                                        /><a href="{i18n:href('statistik.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' aufbereitet; eine Netzwerkvisualisierung aller Daten ist ')"
                                        /><a href="{i18n:href('netzwerk.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' verfügbar.')"/></p>
                                </div>

                                <div class="card-body skos-wrap">
                                    <div class="stats-two-cols">

                                        <div class="stats-col">
                                            <div class="wikidata-layout has-wide-chart">
                                                <div class="wikidata-left">
                                                  <h2><xsl:value-of select="i18n:t('Personenreferenzen')"/></h2>
                                                  <ul class="skos-tree">
                                                  <xsl:for-each select="$u_person_refs">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <xsl:variable name="this" select="."/>
                                                  <xsl:variable name="occTexts" as="xs:string*"
                                                  select="u:occ-texts-for-feature($this, $rels)"/>
                                                  <xsl:variable name="n" select="count($occTexts)"/>

                                                  <xsl:choose>
                                                  <xsl:when test="$n &gt; 0">
                                                  <details>
                                                  <summary class="has-children">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </summary>

                                                  <template data-lazy="">
                                                  <div class="skos-children">
                                                  <xsl:variable name="appsAll" as="xs:string*"
                                                  select="
                                                                                            distinct-values(for $t in $occTexts
                                                                                            return
                                                                                                u:appellations-for($this, $t))"/>

                                                  <xsl:if
                                                  test="exists($appsAll) and contains($this, 'person_e585b2a779019b7e')">
                                                  <div class="skos-note smaller-text indent">
                                                  <strong><xsl:value-of select="i18n:t('Namensvarianten:')"/></strong>
                                                  <xsl:text> </xsl:text>
                                                  <xsl:value-of select="string-join($appsAll, '; ')"
                                                  />
                                                  </div>
                                                  </xsl:if>

                                                  <ul class="skos-tree">
                                                  <xsl:for-each select="$occTexts">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <span class="leaf indent">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="."/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </li>
                                                  </xsl:for-each>
                                                  </ul>
                                                  </div>
                                                  </template>
                                                  </details>
                                                  </xsl:when>

                                                  <xsl:otherwise>
                                                  <span class="leaf">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </xsl:otherwise>
                                                  </xsl:choose>
                                                  </li>
                                                  </xsl:for-each>
                                                  </ul>
                                                </div>

                                                <div class="wikidata-right">
                                                  <xsl:call-template name="emit-right-barchart">
                                                  <xsl:with-param name="rels" select="$rels"/>
                                                  <xsl:with-param name="items"
                                                  select="$u_person_refs"/>
                                                  <xsl:with-param name="kind" select="'persons'"/>
                                                  <xsl:with-param name="chart-id"
                                                  select="'chart-personrefs'"/>
                                                  <xsl:with-param name="chart-title"
                                                  select="concat('Top ', i18n:t('Personenreferenzen'))"/>
                                                  <xsl:with-param name="top" select="20"/>
                                                  </xsl:call-template>
                                                </div>

                                            </div>
                                        </div>

                                        <div class="stats-col">
                                            <div class="wikidata-layout has-wide-chart">
                                                <div class="wikidata-left">
                                                  <h2><xsl:value-of select="i18n:t('Figuren')"/></h2>
                                                  <ul class="skos-tree">
                                                  <xsl:for-each select="$u_characters">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <xsl:variable name="this" select="."/>
                                                  <xsl:variable name="occTexts" as="xs:string*"
                                                  select="u:occ-texts-for-feature($this, $rels)"/>
                                                  <xsl:variable name="n" select="count($occTexts)"/>

                                                  <xsl:choose>
                                                  <xsl:when test="$n &gt; 0">
                                                  <details>
                                                  <summary class="has-children">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </summary>

                                                  <template data-lazy="">
                                                  <div class="skos-children">
                                                  <xsl:variable name="appsAll" as="xs:string*"
                                                  select="
                                                                                            distinct-values(for $t in $occTexts
                                                                                            return
                                                                                                u:appellations-for($this, $t))"/>

                                                  <xsl:if
                                                  test="exists($appsAll) and contains($this, 'person_e585b2a779019b7e')">
                                                  <div class="skos-note smaller-text indent">
                                                  <strong><xsl:value-of select="i18n:t('Namensvarianten:')"/></strong>
                                                  <xsl:text> </xsl:text>
                                                  <xsl:value-of select="string-join($appsAll, '; ')"
                                                  />
                                                  </div>
                                                  </xsl:if>

                                                  <ul class="skos-tree">
                                                  <xsl:for-each select="$occTexts">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <span class="leaf indent">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="."/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </li>
                                                  </xsl:for-each>
                                                  </ul>
                                                  </div>
                                                  </template>
                                                  </details>
                                                  </xsl:when>

                                                  <xsl:otherwise>
                                                  <span class="leaf">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </xsl:otherwise>
                                                  </xsl:choose>
                                                  </li>
                                                  </xsl:for-each>
                                                  </ul>
                                                </div>

                                                <div class="wikidata-right">
                                                  <xsl:call-template name="emit-right-barchart">
                                                  <xsl:with-param name="rels" select="$rels"/>
                                                  <xsl:with-param name="items"
                                                  select="$u_characters"/>
                                                  <xsl:with-param name="kind" select="'characters'"/>
                                                  <xsl:with-param name="chart-id"
                                                  select="'chart-characters'"/>
                                                  <xsl:with-param name="chart-title"
                                                  select="concat('Top ', i18n:t('Figuren'))"/>
                                                  <xsl:with-param name="top" select="20"/>
                                                  </xsl:call-template>
                                                </div>

                                            </div>
                                        </div>

                                    </div>
                                </div>

                            </div>
                        </div>

                        <xsl:call-template name="html_footer"/>
                    </div>
                </body>
            </html>
        </xsl:result-document>

        <!-- references to places -->
        <xsl:result-document href="../html/{i18n:href('orte.html')}">
            <html lang="{$lang}">
                <head>
                    <xsl:call-template name="html_head">
                        <xsl:with-param name="html_title" select="i18n:t('Ortsreferenzen')"/>
                        <xsl:with-param name="html_description"
                            select="i18n:t('Ortsreferenzen in Sappho-Fragmenten und deutschsprachigen Rezeptionszeugnissen.')"/>
                        <xsl:with-param name="current_page" select="i18n:href('orte.html')"/>
                    </xsl:call-template>
                    <script src="https://code.highcharts.com/highcharts.js"/>
                    <script src="./js/feature-statistics.js"/>
                    <script src="./js/details-lazy.js" defer="defer"/>
                </head>
                <body class="page">
                    <div class="hfeed site" id="page">
                        <xsl:call-template name="nav_bar">
                            <xsl:with-param name="current_page" select="i18n:href('orte.html')"/>
                        </xsl:call-template>
                        <div class="container-fluid">
                            <div class="card">
                                <div class="card-header">
                                    <h1><xsl:value-of select="i18n:t('Ortsreferenzen')"/></h1>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('… in den exemplarisch analysierten Rezeptionszeugnissen und Sappho-Fragmenten.')"
                                        /></p>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('Für eine hierarchische Ansicht siehe das ')"
                                        /><a href="{i18n:href('vokabular.html')}"><xsl:value-of select="i18n:t('Vokabular')"/></a><xsl:value-of
                                            select="i18n:t('. Mehr Informationen zur exemplarischen Analyse sind ')"
                                        /><a href="{i18n:href('analyse.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' zu finden. Statistische Auswertungen werden ')"
                                        /><a href="{i18n:href('statistik.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' aufbereitet; eine Netzwerkvisualisierung aller Daten ist ')"
                                        /><a href="{i18n:href('netzwerk.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' verfügbar.')"/></p>
                                </div>
                                <div class="card-body skos-wrap">
                                    <div class="wikidata-layout has-wide-chart">
                                        <div class="wikidata-left">
                                            <ul class="skos-tree">
                                                <xsl:for-each select="$u_places">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <xsl:variable name="this" select="."/>
                                                  <xsl:variable name="occTexts" as="xs:string*"
                                                  select="u:occ-texts-for-feature($this, $rels)"/>
                                                  <xsl:variable name="n" select="count($occTexts)"/>
                                                  <xsl:choose>
                                                  <xsl:when test="$n &gt; 0">
                                                  <details>
                                                  <summary class="has-children">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </summary>
                                                  <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each select="$occTexts">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <span class="leaf indent">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="."/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </li>
                                                  </xsl:for-each>
                                                  </ul>
                                                  </div>
                                                  </template>
                                                  </details>
                                                  </xsl:when>
                                                  <xsl:otherwise>
                                                  <span class="leaf">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </xsl:otherwise>
                                                  </xsl:choose>
                                                  </li>
                                                </xsl:for-each>
                                            </ul>
                                        </div>
                                        <xsl:call-template name="emit-right-barchart">
                                            <xsl:with-param name="rels" select="$rels"/>
                                            <xsl:with-param name="items" select="$u_places"/>
                                            <xsl:with-param name="kind" select="'places'"/>
                                            <xsl:with-param name="chart-id" select="'chart-places'"/>
                                            <xsl:with-param name="chart-title" select="concat('Top ', i18n:t('Orte'))"/>
                                            <xsl:with-param name="top" select="20"/>
                                        </xsl:call-template>
                                    </div>
                                </div>
                            </div>
                        </div>
                        <xsl:call-template name="html_footer"/>
                    </div>
                </body>
            </html>
        </xsl:result-document>

        <!-- references to works -->
        <xsl:result-document href="../html/{i18n:href('werke.html')}">
            <html lang="{$lang}">
                <head>
                    <xsl:call-template name="html_head">
                        <xsl:with-param name="html_title" select="i18n:t('Werkreferenzen und Zitate')"/>
                        <xsl:with-param name="html_description"
                            select="i18n:t('Werkreferenzen und Zitate in Sappho-Fragmenten und deutschsprachigen Rezeptionszeugnissen.')"/>
                        <xsl:with-param name="current_page" select="i18n:href('werke.html')"/>
                    </xsl:call-template>
                    <script src="https://code.highcharts.com/highcharts.js"/>
                    <script src="./js/feature-statistics.js"/>
                    <script src="./js/details-lazy.js" defer="defer"/>
                </head>

                <body class="page">
                    <div class="hfeed site" id="page">
                        <xsl:call-template name="nav_bar">
                            <xsl:with-param name="current_page" select="i18n:href('werke.html')"/>
                        </xsl:call-template>

                        <div class="container-fluid">
                            <div class="card">
                                <div class="card-header">
                                    <h1><xsl:value-of select="i18n:t('Werkreferenzen und Zitate')"/></h1>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('… in den exemplarisch analysierten Rezeptionszeugnissen und Sappho-Fragmenten.')"
                                        /></p>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('Für eine hierarchische Ansicht siehe das ')"
                                        /><a href="{i18n:href('vokabular.html')}"><xsl:value-of select="i18n:t('Vokabular')"/></a><xsl:value-of
                                            select="i18n:t('. Mehr Informationen zur exemplarischen Analyse sind ')"
                                        /><a href="{i18n:href('analyse.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' zu finden. Statistische Auswertungen werden ')"
                                        /><a href="{i18n:href('statistik.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' aufbereitet; eine Netzwerkvisualisierung aller Daten ist ')"
                                        /><a href="{i18n:href('netzwerk.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' verfügbar.')"/></p>
                                </div>

                                <div class="card-body skos-wrap">
                                    <div class="stats-two-cols">

                                        <div class="stats-col">
                                            <div class="wikidata-layout has-wide-chart">

                                                <div class="wikidata-left">
                                                  <h2><xsl:value-of select="i18n:t('Werkreferenzen')"/></h2>

                                                  <ul class="skos-tree">
                                                  <xsl:for-each-group select="$u_works"
                                                  group-by="u:work-target-key(.)">
                                                  <xsl:sort
                                                  select="u:norm-label(u:work-label(current-group()[1]))"/>

                                                  <li>
                                                  <xsl:variable name="grp" select="current-group()"/>
                                                  <xsl:variable name="bestUri"
                                                  select="($grp[u:work-href(.)], $grp)[1]"/>
                                                  <xsl:variable name="thisFeat" select="$bestUri"/>

                                                  <xsl:variable name="actsByRes"
                                                  select="key('acts-by-feature', $grp, $receptionEntities)/@rdf:about"/>
                                                  <xsl:variable name="actsByInline"
                                                  select="key('acts-by-feature2', $grp, $receptionEntities)/@rdf:about"/>
                                                  <xsl:variable name="actsByBacklink" select="
                                                                        key('by-about', $grp, $receptionEntities)
                                                                        /intro:R17i_featureActualizedIn/(@rdf:resource | *[1]/@rdf:about)"/>

                                                  <xsl:variable name="actsOfFeat" as="xs:string*"
                                                  select="distinct-values(($actsByRes, $actsByInline, $actsByBacklink))"/>

                                                  <xsl:variable name="foundOnTexts" as="xs:string*"
                                                  select="
                                                                        distinct-values(
                                                                        key('by-about', $actsOfFeat, $receptionEntities)
                                                                        /intro:R18i_actualizationFoundOn/(@rdf:resource | *[1]/@rdf:about)
                                                                        )"/>

                                                  <xsl:variable name="occTexts" as="xs:string*"
                                                  select="distinct-values($foundOnTexts[matches(., '/bibl_')])"/>

                                                  <xsl:variable name="n" select="count($occTexts)"/>

                                                  <xsl:choose>
                                                  <xsl:when test="$n &gt; 0">
                                                  <details>
                                                  <summary class="has-children">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$thisFeat"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </summary>

                                                  <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each select="$occTexts">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <span class="leaf indent">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="."/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </li>
                                                  </xsl:for-each>
                                                  </ul>
                                                  </div>
                                                  </template>
                                                  </details>
                                                  </xsl:when>

                                                  <xsl:otherwise>
                                                  <span class="leaf">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$thisFeat"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </xsl:otherwise>
                                                  </xsl:choose>
                                                  </li>
                                                  </xsl:for-each-group>
                                                  </ul>
                                                </div>

                                                <div class="wikidata-right">
                                                  <xsl:call-template name="emit-right-barchart">
                                                  <xsl:with-param name="rels" select="$rels"/>
                                                  <xsl:with-param name="items" select="$u_works"/>
                                                  <xsl:with-param name="kind" select="'works'"/>
                                                  <xsl:with-param name="chart-id"
                                                  select="'chart-works'"/>
                                                  <xsl:with-param name="chart-title"
                                                  select="concat('Top ', i18n:t('Werkreferenzen'))"/>
                                                  <xsl:with-param name="top" select="10"/>
                                                  </xsl:call-template>
                                                </div>

                                            </div>
                                        </div>

                                        <div class="stats-col">
                                            <div class="wikidata-layout has-wide-chart">

                                                <div class="wikidata-left">
                                                  <h2><xsl:value-of select="i18n:t('Zitate')"/></h2>

                                                  <ul class="skos-tree">
                                                  <xsl:for-each-group select="$u_work_passages"
                                                  group-by="u:norm-label(u:label(.))">
                                                  <xsl:sort select="current-grouping-key()"/>

                                                  <li>
                                                  <xsl:variable name="grp" select="current-group()"/>
                                                  <xsl:variable name="best" select="$grp[1]"/>

                                                  <xsl:variable name="occTexts" as="xs:string*"
                                                  select="
                                                                        distinct-values(
                                                                        for $tp in $grp
                                                                        return
                                                                            u:passage-citing-texts($tp)
                                                                        )"/>

                                                  <xsl:variable name="n" select="count($occTexts)"/>

                                                  <xsl:choose>
                                                  <xsl:when test="$n &gt; 0">
                                                  <details>
                                                  <summary class="has-children">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$best"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </summary>

                                                  <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each select="$occTexts">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <span class="leaf indent">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="."/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </li>
                                                  </xsl:for-each>
                                                  </ul>
                                                  </div>
                                                  </template>
                                                  </details>
                                                  </xsl:when>

                                                  <xsl:otherwise>
                                                  <span class="leaf">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$best"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </xsl:otherwise>
                                                  </xsl:choose>
                                                  </li>
                                                  </xsl:for-each-group>
                                                  </ul>
                                                </div>

                                                <div class="wikidata-right">
                                                  <xsl:call-template name="emit-right-barchart">
                                                  <xsl:with-param name="rels" select="$rels"/>
                                                  <xsl:with-param name="items"
                                                  select="$u_work_passages"/>
                                                  <xsl:with-param name="kind"
                                                  select="'workpassages'"/>
                                                  <xsl:with-param name="chart-id"
                                                  select="'chart-workpassages'"/>
                                                  <xsl:with-param name="chart-title"
                                                  select="concat('Top ', i18n:t('Zitate'))"/>
                                                  <xsl:with-param name="top" select="6"/>
                                                  </xsl:call-template>
                                                </div>

                                            </div>
                                        </div>

                                    </div>
                                </div>

                            </div>
                        </div>

                        <xsl:call-template name="html_footer"/>
                    </div>
                </body>
            </html>
        </xsl:result-document>

        <!-- topoi -->
        <xsl:result-document href="../html/{i18n:href('topoi.html')}">
            <html lang="{$lang}">
                <head>
                    <xsl:call-template name="html_head">
                        <xsl:with-param name="html_title" select="i18n:t('Rhetorische Topoi')"/>
                        <xsl:with-param name="html_description"
                            select="i18n:t('Rhetorische Topoi in Sappho-Fragmenten und deutschsprachigen Rezeptionszeugnissen.')"/>
                        <xsl:with-param name="current_page" select="i18n:href('topoi.html')"/>
                    </xsl:call-template>
                    <script src="https://code.highcharts.com/highcharts.js"/>
                    <script src="./js/feature-statistics.js"/>
                    <script src="./js/details-lazy.js" defer="defer"/>
                </head>
                <body class="page">
                    <div class="hfeed site" id="page">
                        <xsl:call-template name="nav_bar">
                            <xsl:with-param name="current_page" select="i18n:href('topoi.html')"/>
                        </xsl:call-template>
                        <div class="container-fluid">
                            <div class="card">
                                <div class="card-header">
                                    <h1><xsl:value-of select="i18n:t('Rhetorische Topoi')"/></h1>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('… in den exemplarisch analysierten Rezeptionszeugnissen und Sappho-Fragmenten.')"
                                        /></p>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('Mehr Informationen zur exemplarischen Analyse sind ')"
                                        /><a href="{i18n:href('analyse.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' zu finden. Statistische Auswertungen werden ')"
                                        /><a href="{i18n:href('statistik.html')}"
                                            ><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' aufbereitet; eine Netzwerkvisualisierung aller Daten ist ')"
                                        /><a href="{i18n:href('netzwerk.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' verfügbar.')"/></p>
                                </div>
                                <div class="card-body skos-wrap">
                                    <div class="wikidata-layout has-wide-chart">
                                        <div class="wikidata-left">
                                            <ul class="skos-tree">
                                                <xsl:for-each select="$u_topoi">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <xsl:variable name="this" select="."/>
                                                  <xsl:variable name="occTexts" as="xs:string*"
                                                  select="u:occ-texts-for-feature($this, $rels)"/>
                                                  <xsl:variable name="n" select="count($occTexts)"/>
                                                  <xsl:choose>
                                                  <xsl:when test="$n &gt; 0">
                                                  <details>
                                                  <summary class="has-children">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </summary>
                                                  <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each select="$occTexts">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <span class="leaf indent">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="."/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </li>
                                                  </xsl:for-each>
                                                  </ul>
                                                  </div>
                                                  </template>
                                                  </details>
                                                  </xsl:when>
                                                  <xsl:otherwise>
                                                  <span class="leaf">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </xsl:otherwise>
                                                  </xsl:choose>
                                                  </li>
                                                </xsl:for-each>
                                            </ul>
                                        </div>
                                        <xsl:call-template name="emit-right-barchart">
                                            <xsl:with-param name="rels" select="$rels"/>
                                            <xsl:with-param name="items" select="$u_topoi"/>
                                            <xsl:with-param name="kind" select="'topoi'"/>
                                            <xsl:with-param name="chart-id" select="'chart-topoi'"/>
                                            <xsl:with-param name="chart-title" select="concat('Top ', i18n:t('Topoi'))"/>
                                            <xsl:with-param name="top" select="20"/>
                                        </xsl:call-template>
                                    </div>
                                </div>
                            </div>
                        </div>
                        <xsl:call-template name="html_footer"/>
                    </div>
                </body>
            </html>
        </xsl:result-document>

        <!-- motifs -->
        <xsl:result-document href="../html/{i18n:href('motive.html')}">
            <html lang="{$lang}">
                <head>
                    <xsl:call-template name="html_head">
                        <xsl:with-param name="html_title" select="i18n:t('Motive')"/>
                        <xsl:with-param name="html_description"
                            select="i18n:t('Motive in Sappho-Fragmenten und deutschsprachigen Rezeptionszeugnissen.')"/>
                        <xsl:with-param name="current_page" select="i18n:href('motive.html')"/>
                    </xsl:call-template>
                    <script src="https://code.highcharts.com/highcharts.js"/>
                    <script src="./js/feature-statistics.js"/>
                    <script src="./js/details-lazy.js" defer="defer"/>
                </head>
                <body class="page">
                    <div class="hfeed site" id="page">
                        <xsl:call-template name="nav_bar">
                            <xsl:with-param name="current_page" select="i18n:href('motive.html')"/>
                        </xsl:call-template>
                        <div class="container-fluid">
                            <div class="card">
                                <div class="card-header">
                                    <h1><xsl:value-of select="i18n:t('Motive')"/></h1>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('… in den exemplarisch analysierten Rezeptionszeugnissen und Sappho-Fragmenten.')"
                                        /></p>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('Für eine hierarchische Ansicht siehe das ')"
                                        /><a href="{i18n:href('vokabular.html')}"><xsl:value-of select="i18n:t('Vokabular')"/></a><xsl:value-of
                                            select="i18n:t('. Mehr Informationen zur exemplarischen Analyse sind ')"
                                        /><a href="{i18n:href('analyse.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' zu finden. Statistische Auswertungen werden ')"
                                        /><a href="{i18n:href('statistik.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' aufbereitet; eine Netzwerkvisualisierung aller Daten ist ')"
                                        /><a href="{i18n:href('netzwerk.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' verfügbar.')"/></p>
                                </div>
                                <div class="card-body skos-wrap">
                                    <div class="wikidata-layout has-wide-chart">
                                        <div class="wikidata-left">
                                            <ul class="skos-tree">
                                                <xsl:for-each select="$u_motifs">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <xsl:variable name="this" select="."/>
                                                  <xsl:variable name="occTexts" as="xs:string*"
                                                  select="u:occ-texts-for-feature($this, $rels)"/>
                                                  <xsl:variable name="n" select="count($occTexts)"/>
                                                  <xsl:choose>
                                                  <xsl:when test="$n &gt; 0">
                                                  <details>
                                                  <summary class="has-children">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </summary>
                                                  <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each select="$occTexts">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <span class="leaf indent">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="."/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </li>
                                                  </xsl:for-each>
                                                  </ul>
                                                  </div>
                                                  </template>
                                                  </details>
                                                  </xsl:when>
                                                  <xsl:otherwise>
                                                  <span class="leaf">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </xsl:otherwise>
                                                  </xsl:choose>
                                                  </li>
                                                </xsl:for-each>
                                            </ul>
                                        </div>
                                        <xsl:call-template name="emit-right-barchart">
                                            <xsl:with-param name="rels" select="$rels"/>
                                            <xsl:with-param name="items" select="$u_motifs"/>
                                            <xsl:with-param name="kind" select="'motifs'"/>
                                            <xsl:with-param name="chart-id" select="'chart-motifs'"/>
                                            <xsl:with-param name="chart-title" select="concat('Top ', i18n:t('Motive'))"/>
                                            <xsl:with-param name="top" select="20"/>
                                        </xsl:call-template>
                                    </div>
                                </div>
                            </div>
                        </div>
                        <xsl:call-template name="html_footer"/>
                    </div>
                </body>
            </html>
        </xsl:result-document>

        <!-- topics -->
        <xsl:result-document href="../html/{i18n:href('themen.html')}">
            <html lang="{$lang}">
                <head>
                    <xsl:call-template name="html_head">
                        <xsl:with-param name="html_title" select="i18n:t('Themen')"/>
                        <xsl:with-param name="html_description"
                            select="i18n:t('Themen in Sappho-Fragmenten und deutschsprachigen Rezeptionszeugnissen.')"/>
                        <xsl:with-param name="current_page" select="i18n:href('themen.html')"/>
                    </xsl:call-template>
                    <script src="https://code.highcharts.com/highcharts.js"/>
                    <script src="./js/feature-statistics.js"/>
                    <script src="./js/details-lazy.js" defer="defer"/>
                </head>
                <body class="page">
                    <div class="hfeed site" id="page">
                        <xsl:call-template name="nav_bar">
                            <xsl:with-param name="current_page" select="i18n:href('themen.html')"/>
                        </xsl:call-template>
                        <div class="container-fluid">
                            <div class="card">
                                <div class="card-header">
                                    <h1><xsl:value-of select="i18n:t('Themen')"/></h1>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('… in den exemplarisch analysierten Rezeptionszeugnissen und Sappho-Fragmenten.')"
                                        /></p>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('Für eine hierarchische Ansicht siehe das ')"
                                        /><a href="{i18n:href('vokabular.html')}"><xsl:value-of select="i18n:t('Vokabular')"/></a><xsl:value-of
                                            select="i18n:t('. Mehr Informationen zur exemplarischen Analyse sind ')"
                                        /><a href="{i18n:href('analyse.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' zu finden. Statistische Auswertungen werden ')"
                                        /><a href="{i18n:href('statistik.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' aufbereitet; eine Netzwerkvisualisierung aller Daten ist ')"
                                        /><a href="{i18n:href('netzwerk.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' verfügbar.')"/></p>
                                </div>
                                <div class="card-body skos-wrap">
                                    <div class="wikidata-layout has-wide-chart">
                                        <div class="wikidata-left">
                                            <ul class="skos-tree">
                                                <xsl:for-each select="$u_topics">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <xsl:variable name="this" select="."/>
                                                  <xsl:variable name="occTexts" as="xs:string*"
                                                  select="u:occ-texts-for-feature($this, $rels)"/>
                                                  <xsl:variable name="n" select="count($occTexts)"/>
                                                  <xsl:choose>
                                                  <xsl:when test="$n &gt; 0">
                                                  <details>
                                                  <summary class="has-children">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </summary>
                                                  <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each select="$occTexts">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <span class="leaf indent">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="."/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </li>
                                                  </xsl:for-each>
                                                  </ul>
                                                  </div>
                                                  </template>
                                                  </details>
                                                  </xsl:when>
                                                  <xsl:otherwise>
                                                  <span class="leaf">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </xsl:otherwise>
                                                  </xsl:choose>
                                                  </li>
                                                </xsl:for-each>
                                            </ul>
                                        </div>
                                        <xsl:call-template name="emit-right-barchart">
                                            <xsl:with-param name="rels" select="$rels"/>
                                            <xsl:with-param name="items" select="$u_topics"/>
                                            <xsl:with-param name="kind" select="'topics'"/>
                                            <xsl:with-param name="chart-id" select="'chart-topics'"/>
                                            <xsl:with-param name="chart-title" select="concat('Top ', i18n:t('Themen'))"/>
                                            <xsl:with-param name="top" select="20"/>
                                        </xsl:call-template>
                                    </div>
                                </div>
                            </div>
                        </div>
                        <xsl:call-template name="html_footer"/>
                    </div>
                </body>
            </html>
        </xsl:result-document>

        <!-- plots -->
        <xsl:result-document href="../html/{i18n:href('stoffe.html')}">
            <html lang="{$lang}">
                <head>
                    <xsl:call-template name="html_head">
                        <xsl:with-param name="html_title" select="i18n:t('Stoffe')"/>
                        <xsl:with-param name="html_description"
                            select="i18n:t('Stoffe und Stoffvarianten in Sappho-Fragmenten und deutschsprachigen Rezeptionszeugnissen.')"/>
                        <xsl:with-param name="current_page" select="i18n:href('stoffe.html')"/>
                    </xsl:call-template>
                    <script src="https://code.highcharts.com/highcharts.js"/>
                    <script src="./js/feature-statistics.js"/>
                    <script src="./js/details-lazy.js" defer="defer"/>
                </head>
                <body class="page">
                    <div class="hfeed site" id="page">
                        <xsl:call-template name="nav_bar">
                            <xsl:with-param name="current_page" select="i18n:href('stoffe.html')"/>
                        </xsl:call-template>
                        <div class="container-fluid">
                            <div class="card">
                                <div class="card-header">
                                    <h1><xsl:value-of select="i18n:t('Stoffe')"/></h1>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('… in den exemplarisch analysierten Rezeptionszeugnissen und Sappho-Fragmenten.')"
                                        /></p>
                                    <p class="align-left"><xsl:value-of
                                            select="i18n:t('Für eine hierarchische Ansicht siehe das ')"
                                        /><a href="{i18n:href('vokabular.html')}"><xsl:value-of select="i18n:t('Vokabular')"/></a><xsl:value-of
                                            select="i18n:t('. Mehr Informationen zur exemplarischen Analyse sind ')"
                                        /><a href="{i18n:href('analyse.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' zu finden. Statistische Auswertungen werden ')"
                                        /><a href="{i18n:href('statistik.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' aufbereitet; eine Netzwerkvisualisierung aller Daten ist ')"
                                        /><a href="{i18n:href('netzwerk.html')}"><xsl:value-of select="i18n:t('hier')"/></a><xsl:value-of
                                            select="i18n:t(' verfügbar.')"/></p>
                                </div>
                                <div class="card-body skos-wrap">
                                    <div class="wikidata-layout has-wide-chart">
                                        <div class="wikidata-left">
                                            <ul class="skos-tree">
                                                <xsl:for-each select="$u_plots">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <xsl:variable name="this" select="."/>
                                                  <xsl:variable name="occTexts" as="xs:string*"
                                                  select="u:occ-texts-for-feature($this, $rels)"/>
                                                  <xsl:variable name="n" select="count($occTexts)"/>
                                                  <xsl:choose>
                                                  <xsl:when test="$n &gt; 0">
                                                  <details>
                                                  <summary class="has-children">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </summary>
                                                  <template data-lazy="">
                                                  <div class="skos-children">
                                                  <ul class="skos-tree">
                                                  <xsl:for-each select="$occTexts">
                                                  <xsl:sort select="lower-case(u:label(.))"/>
                                                  <li>
                                                  <span class="leaf indent">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="."/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </li>
                                                  </xsl:for-each>
                                                  </ul>
                                                  </div>
                                                  </template>
                                                  </details>
                                                  </xsl:when>
                                                  <xsl:otherwise>
                                                  <span class="leaf">
                                                  <xsl:call-template name="render-label-with-icon">
                                                  <xsl:with-param name="uri" select="$this"/>
                                                  </xsl:call-template>
                                                  <xsl:call-template name="emit-count">
                                                  <xsl:with-param name="n" select="$n"/>
                                                  </xsl:call-template>
                                                  </span>
                                                  </xsl:otherwise>
                                                  </xsl:choose>
                                                  </li>
                                                </xsl:for-each>
                                            </ul>
                                        </div>
                                        <xsl:call-template name="emit-right-barchart">
                                            <xsl:with-param name="rels" select="$rels"/>
                                            <xsl:with-param name="items" select="$u_plots"/>
                                            <xsl:with-param name="kind" select="'plots'"/>
                                            <xsl:with-param name="chart-id" select="'chart-plots'"/>
                                            <xsl:with-param name="chart-title" select="concat('Top ', i18n:t('Stoffe'))"/>
                                            <xsl:with-param name="top" select="20"/>
                                        </xsl:call-template>
                                    </div>
                                </div>
                            </div>
                        </div>
                        <xsl:call-template name="html_footer"/>
                    </div>
                </body>
            </html>
        </xsl:result-document>
    </xsl:template>

</xsl:stylesheet>
