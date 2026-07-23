#!/usr/bin/env python3
"""
freeswitch_api.py
Serve dynamic XML configuration to FreeSWITCH via mod_xml_curl.
"""

from flask import Flask, request, Response
import sqlite3

app = Flask(__name__)
DB_PATH = '/var/lib/freeswitch/db/users.db'


@app.route('/freeswitch/directory', methods=['POST'])
def directory():
    """Return user XML based on registration request."""
    user = request.form.get('user', '')
    domain = request.form.get('domain', '')
    action = request.form.get('action', '')

    if not user:
        return not_found()

    # Look up user in database
    conn = sqlite3.connect(DB_PATH)
    cursor = conn.cursor()
    cursor.execute(
        'SELECT password, name, caller_id FROM users WHERE extension = ?',
        (user,)
    )
    row = cursor.fetchone()
    conn.close()

    if not row:
        return not_found()

    password, name, caller_id = row

    xml = f'''<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<document type="freeswitch/xml">
  <section name="directory">
    <domain name="{domain}">
      <user id="{user}">
        <params>
          <param name="password" value="{password}"/>
          <param name="vm-password" value="{user}"/>
        </params>
        <variables>
          <variable name="user_context" value="default"/>
          <variable name="effective_caller_id_name" value="{name}"/>
          <variable name="effective_caller_id_number" value="{caller_id or user}"/>
        </variables>
      </user>
    </domain>
  </section>
</document>'''

    return Response(xml, mimetype='text/xml')


@app.route('/freeswitch/dialplan', methods=['POST'])
def dialplan():
    """Return dynamic dialplan XML."""
    dest = request.form.get('Caller-Destination-Number', '')
    context = request.form.get('Caller-Context', 'default')
    caller = request.form.get('Caller-Caller-ID-Number', '')

    # Example: route based on database lookup
    conn = sqlite3.connect(DB_PATH)
    cursor = conn.cursor()
    cursor.execute(
        'SELECT action, target FROM routes WHERE pattern = ? AND context = ?',
        (dest, context)
    )
    row = cursor.fetchone()
    conn.close()

    if row:
        action_type, target = row
        xml = f'''<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<document type="freeswitch/xml">
  <section name="dialplan">
    <context name="{context}">
      <extension name="dynamic_route">
        <condition field="destination_number" expression="^{dest}$">
          <action application="{action_type}" data="{target}"/>
        </condition>
      </extension>
    </context>
  </section>
</document>'''
    else:
        xml = not_found_xml()

    return Response(xml, mimetype='text/xml')


def not_found():
    return Response(not_found_xml(), mimetype='text/xml')


def not_found_xml():
    return '''<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<document type="freeswitch/xml">
  <section name="result">
    <result status="not found"/>
  </section>
</document>'''


if __name__ == '__main__':
    app.run(host='127.0.0.1', port=8080)
