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

public class UndoBraindumpRemove : UndoItem {

  private string _text;
  private int    _index;
  private Node?  _node;
  private int    _node_index;
  private Node?  _parent;

  //-------------------------------------------------------------
  // Default constructor
  public UndoBraindumpRemove( string text, int index, Node? node ) {
    base( (node == null) ? _( "braindump deletion" ) : _( "braindump apply" ) );
    _text  = text;
    _index = index;
    _node  = node;
    if( node != null ) {
      _parent = _node.parent;
    }
  }

  //-------------------------------------------------------------
  // Performs an undo operation for this data
  public override void undo( MindMap map ) {
    if( _node != null ) {
      if( _node.parent == null ) {
        _node_index = map.model.root_index( _node );
        map.model.remove_root_node( _node );
      } else {
        _node_index = _node.index();
        _node.detach( _node.side );
      }
      map.set_current_node( null );
      map.queue_draw();
      map.auto_save();
    }
    map.model.braindump.insert_val( _index, _text );
    map.win.braindump.add_idea( map, _text, _index );
  }

  //-------------------------------------------------------------
  // Performs a redo operation
  public override void redo( MindMap map ) {
    if( _node != null ) {
      if( _parent == null ) {
        map.model.add_root( _node, _node_index );
      } else {
        _node.attach( _parent, _node_index, null );
      }
      map.set_current_node( _node );
      map.queue_draw();
      map.auto_save();
    }
    map.model.braindump.remove_index( _index );
    map.win.braindump.remove_idea( _index );
  }

}
