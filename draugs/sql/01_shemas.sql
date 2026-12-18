-- 01_shemas.sql : XSD shēmu reģistrēšana datu bāzē binārai XML glabāšanai
-- LOCAL => TRUE  - shēma redzama tikai lietotāja shēmā
-- GENTYPES/GENTABLES => FALSE - netiek veidoti objektu tipi un tabulas (tie vajadzīgi tikai objektu-relāciju glabāšanai)
-- OPTIONS => REGISTER_BINARYXML - shēma tiek reģistrēta binārajai XML glabāšanai
begin
  dbms_xmlschema.registerSchema(
    schemaurl => 'produkts.xsd',
    schemadoc => q'~<?xml version="1.0" encoding="UTF-8"?>
<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema" elementFormDefault="qualified">
  <xs:element name="produkts">
    <xs:complexType>
      <xs:sequence>
        <xs:element name="nosaukums" type="xs:string"/>
        <xs:element name="kategorija" type="xs:string"/>
        <xs:element name="razotajs">
          <xs:complexType>
            <xs:simpleContent>
              <xs:extension base="xs:string">
                <xs:attribute name="valsts" type="xs:string" use="required"/>
              </xs:extension>
            </xs:simpleContent>
          </xs:complexType>
        </xs:element>
        <xs:element name="cena">
          <xs:complexType>
            <xs:simpleContent>
              <xs:extension base="xs:decimal">
                <xs:attribute name="valuta" type="xs:string" use="required"/>
              </xs:extension>
            </xs:simpleContent>
          </xs:complexType>
        </xs:element>
        <xs:element name="noliktava">
          <xs:complexType>
            <xs:sequence>
              <xs:element name="atlikums" maxOccurs="unbounded">
                <xs:complexType>
                  <xs:simpleContent>
                    <xs:extension base="xs:integer">
                      <xs:attribute name="vieta" type="xs:string" use="required"/>
                    </xs:extension>
                  </xs:simpleContent>
                </xs:complexType>
              </xs:element>
            </xs:sequence>
          </xs:complexType>
        </xs:element>
        <xs:element name="ipasibas">
          <xs:complexType>
            <xs:sequence>
              <xs:element name="ipasiba" minOccurs="0" maxOccurs="unbounded">
                <xs:complexType>
                  <xs:simpleContent>
                    <xs:extension base="xs:string">
                      <xs:attribute name="nosaukums" type="xs:string" use="required"/>
                    </xs:extension>
                  </xs:simpleContent>
                </xs:complexType>
              </xs:element>
            </xs:sequence>
          </xs:complexType>
        </xs:element>
      </xs:sequence>
      <xs:attribute name="kods" type="xs:string" use="required"/>
      <xs:attribute name="aktivs" type="xs:boolean" use="required"/>
    </xs:complexType>
  </xs:element>
</xs:schema>
~',
    local     => true,
    gentypes  => false,
    gentables => false,
    options   => dbms_xmlschema.REGISTER_BINARYXML);
  dbms_xmlschema.registerSchema(
    schemaurl => 'pasutijums.xsd',
    schemadoc => q'~<?xml version="1.0" encoding="UTF-8"?>
<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema" elementFormDefault="qualified">
  <xs:element name="pasutijums">
    <xs:complexType>
      <xs:sequence>
        <xs:element name="datums" type="xs:date"/>
        <xs:element name="klients">
          <xs:complexType>
            <xs:sequence>
              <xs:element name="vards" type="xs:string"/>
              <xs:element name="uzvards" type="xs:string"/>
              <xs:element name="epasts" type="xs:string"/>
              <xs:element name="pilseta" type="xs:string"/>
            </xs:sequence>
            <xs:attribute name="id" type="xs:string" use="required"/>
          </xs:complexType>
        </xs:element>
        <xs:element name="piegade">
          <xs:complexType>
            <xs:sequence>
              <xs:element name="adrese" type="xs:string"/>
              <xs:element name="cena" type="xs:decimal"/>
            </xs:sequence>
            <xs:attribute name="veids" use="required">
              <xs:simpleType>
                <xs:restriction base="xs:string">
                  <xs:enumeration value="kurjers"/>
                  <xs:enumeration value="pakomāts"/>
                  <xs:enumeration value="veikals"/>
                </xs:restriction>
              </xs:simpleType>
            </xs:attribute>
          </xs:complexType>
        </xs:element>
        <xs:element name="rindas">
          <xs:complexType>
            <xs:sequence>
              <xs:element name="rinda" maxOccurs="unbounded">
                <xs:complexType>
                  <xs:attribute name="produkts" type="xs:string" use="required"/>
                  <xs:attribute name="daudzums" type="xs:positiveInteger" use="required"/>
                  <xs:attribute name="cena" type="xs:decimal" use="required"/>
                </xs:complexType>
              </xs:element>
            </xs:sequence>
          </xs:complexType>
        </xs:element>
        <xs:element name="summa" type="xs:decimal"/>
      </xs:sequence>
      <xs:attribute name="nr" type="xs:positiveInteger" use="required"/>
      <xs:attribute name="statuss" use="required">
        <xs:simpleType>
          <xs:restriction base="xs:string">
            <xs:enumeration value="jauns"/>
            <xs:enumeration value="apmaksāts"/>
            <xs:enumeration value="nosūtīts"/>
            <xs:enumeration value="piegādāts"/>
            <xs:enumeration value="atcelts"/>
          </xs:restriction>
        </xs:simpleType>
      </xs:attribute>
    </xs:complexType>
  </xs:element>
</xs:schema>
~',
    local     => true,
    gentypes  => false,
    gentables => false,
    options   => dbms_xmlschema.REGISTER_BINARYXML);
end;
/
select schema_url, local, binary from user_xml_schemas;
