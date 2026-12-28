/*
* Copyright (c) 2018-2026 (https://github.com/phase1geo/Minder)
*
* This program is free software; you can redistribute it and/or
* modify it under the terms of the GNU General Public
* License as published by the Free Software Foundation; either
* version 2 of the License, or (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
* General Public License for more details.
*
* You should have received a copy of the GNU General Public
* License along with this program; if not, write to the
* Free Software Foundation, Inc., 51 Franklin Street, Fifth Floor,
* Boston, MA 02110-1301 USA
*
* Authored by: Trevor Williams <phase1geo@gmail.com>
*/

using Gtk;

public class UndoConnectionChange : UndoItem {

  Connection _connection;
  Connection _old_state;
  Connection _new_state;

  //-------------------------------------------------------------
  // Constructor for adding/removing/changing a connection
  public UndoConnectionChange( MindMap map, string name, Connection old_state, Connection connection ) {
    base( name );
    _connection = connection;
    _old_state  = old_state;
    _new_state  = new Connection.from_connection( map, connection );
  }

  //-------------------------------------------------------------
  // Restores the connection to the given state
  private void restore_state( MindMap map, Connection state ) {
    _connection.restore( map, state );
    map.set_current_connection( _connection );
    map.queue_draw();
    map.auto_save();
  }

  //-------------------------------------------------------------
  // Undoes a connection change
  public override void undo( MindMap map ) {
    restore_state( map, _old_state );
  }

  //-------------------------------------------------------------
  // Redoes a connection change
  public override void redo( MindMap map ) {
    restore_state( map, _new_state );
  }

}
